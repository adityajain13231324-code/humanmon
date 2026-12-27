extends SceneTree
## Chapter 5 on the real screens (docs/CHAPTER5.md): Marisol's ferry up the river, Scrap Canyon (the magnet field,
## SMASH rocks), Ironmouth (Dagny, Big Lou's crane, Hulk's trust test, the gate, Jun), the Dead Foundry (the belts, the
## stamping press and STILL, the molten channel and STEP), the Iron Warden's armour plates and its fall, the town
## cooling down and Ms. Reed's book (the Chapter 6 hook), the Journal and the Town Map.
## godot --headless --fixed-fps 120 --path . -s tests/chapter5_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"
const MAPS := ["scrap_canyon", "ironmouth", "ironmouth_center", "ironmouth_mart", "ironmouth_garage", "ironmouth_office",
	"dead_foundry", "foundry_crucible"]

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://chapter5_test_%d.json" % Time.get_ticks_usec()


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


func face_and_use(w: OverworldScreen, at: Vector2i, dir: String, choice := 0) -> String:
	w.player.place(at)
	w.player.face(dir)
	w.call("_interact")
	return await drive(w, choice)


## Steps once from `at` and lets the map carry you (magnet plates, belts) until you stop. Returns where you end up.
func ride(w: OverworldScreen, at: Vector2i, dir: String) -> Vector2i:
	w.player.place(at)
	w.set("_blocked_direction", "")
	w.call("_try_step", dir)
	for _i in range(400):
		if not w.player.frame_walk and not w.player.moving:
			w.call("_advance_player", 1)
			if not w.player.frame_walk:
				break
		w.call("_advance_player", 4)
	var cell := w.player.cell
	await drive(w, 0)      # a pickup at the end of the ride says its line
	return cell


## Every cell reachable from `from` with every power (STEP gaps, STILL things and smash rocks count as open), slides
## counted as plain floor (the maker scripts check the slides' own way through).
func reachable(m: TownMap, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d: Vector2i in TownMap.DIRS.values():
			var n: Vector2i = c + d
			if seen.has(n) or not m.in_bounds(n) or m.is_blocked(n):
				continue
			seen[n] = true
			queue.append(n)
	return seen


func data_test() -> void:
	var text := StoryText.load_file()
	check(text.errors.is_empty(), "the dialogue files load (%s)" % str(text.errors))
	for id in MAPS:
		check(Story.MAPS.has(id), "%s is a Story map" % id)
		var m := TownMap.load_file(PATH % id)
		check(m.errors.is_empty() and text.check_map(m).is_empty(), "%s loads and everyone on it has lines (%s)" % [id, str(m.errors + text.check_map(m))])
		for n: Dictionary in m.npcs:
			check(not m.is_blocked(Vector2i(int(n["x"]), int(n["y"]))), "%s stands on a walkable cell" % n["id"])
		for s: Dictionary in m.signs:
			for c: Array in s["cells"]:
				check(m.is_blocked(Vector2i(int(c[0]), int(c[1]))), "sign %s stands on a blocked cell" % s["id"])
		for w: Dictionary in m.warps:
			var to := TownMap.load_file(PATH % str(w["to"]))
			check(to.errors.is_empty() and to.spawns.has(str(w.get("spawn", "entrance"))), "%s: the way to %s lands on a spawn (%s)" % [id, w["to"], w.get("spawn", "")])
		for r: Dictionary in m.smash_rocks:
			check(not m.is_blocked(Vector2i(int(r["x"]), int(r["y"]))), "smash rock %s stands on a walkable cell (blocked while it stands)" % r["id"])
		check(ResourceLoader.exists(m.ground_path), "%s has its ground picture" % id)
	for id in ["scrap_canyon", "ironmouth", "dead_foundry", "foundry_crucible"]:
		var m := TownMap.load_file(PATH % id)
		var start := Vector2i(int(m.spawn("entrance")[0]), int(m.spawn("entrance")[1]))
		var reach := reachable(m, start)
		if id == "ironmouth":
			reach.merge(reachable(m, Vector2i(32, 10)))      # the scrapyard, by crane
		for p: Dictionary in m.pickups:
			check(reach.has(Vector2i(int(p["x"]), int(p["y"]))), "pickup %s can be reached" % p["id"])
	for path in FieldPowers.SMASH_TEXTURES.values():
		check(ResourceLoader.exists(str(path)), "the SMASH picture %s is in" % path)
	# the magnet field: five rows across the canyon, a lane north and a lane south
	var sc := TownMap.load_file(PATH % "scrap_canyon")
	check(str(sc.slides.get(Vector2i(20, 22), "")) == "left" and str(sc.slides.get(Vector2i(29, 22), "")) == "up"
		and str(sc.slides.get(Vector2i(33, 22), "")) == "down" and str(sc.slides.get(Vector2i(8, 22), "")) == "down", "the magnet field pulls west, with a lane north and a lane back")
	# Ironmouth: the scrapyard ring can only be reached by crane, the gate is shut until Dagny opens it
	var im := TownMap.load_file(PATH % "ironmouth")
	check(not reachable(im, Vector2i(23, 37)).has(Vector2i(32, 10)), "the scrapyard ring is only reached by Big Lou's crane")
	var gate_shut := false
	for o: Dictionary in im.overlays:
		if str(o.get("hide_if", "")) == "im_gate_open" and not (o.get("blocks", []) as Array).is_empty():
			gate_shut = true
	check(gate_shut, "the foundry gate is shut until Dagny opens it")
	# the foundry: the press is a STILL thing, the channel a STEP gap, the belts stop once the Warden falls
	var df := TownMap.load_file(PATH % "dead_foundry")
	check(df.still_things.size() == 1 and str(df.still_things[0]["id"]) == "df_press" and ResourceLoader.exists(str(df.still_things[0]["texture"])), "the stamping press is a STILL thing")
	check(df.step_gaps.size() == 1, "the molten channel is a STEP gap")
	check(str(df.slides_off_if.get(Vector2i(10, 16), "")) == "iron_warden_defeated", "the belts stop once the Warden falls")
	# battle data: every encounter here exists, and the Iron Warden has its plates
	var db: ContentDB = main.get("content")
	for id in ["sc_nia", "sc_duke", "sc_rivet_twins", "trust_hulk", "im_jun", "df_smelter_blots", "df_valdis", "iron_warden"]:
		check(db.encounters.has(id), "encounter %s exists" % id)
	var warden: CharacterDef = db.get_character("iron_warden")
	check(warden != null and warden.plates == 3 and warden.kind == "boss" and warden.stone == "power", "the Iron Warden is a Power boss with 3 plates")
	check(Story.WARDEN_STONES.get("iron_warden_defeated", "") == "power", "beating it wakes the Power Stone")
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	for area in ["scrap_canyon", "dead_foundry"]:
		var a: Dictionary = wild["areas"].get(area, {})
		var m := TownMap.load_file(PATH % area)
		var grass := 0
		for patch: Array in a.get("patches", []):
			for x in range(int(patch[0]), int(patch[0]) + int(patch[2])):
				for y in range(int(patch[1]), int(patch[1]) + int(patch[3])):
					if m.is_tall_grass(Vector2i(x, y)):
						grass += 1
		check(grass >= 30, "%s has wild heroes in its tall grass (%d cells)" % [area, grass])
	# the Journal and the Town Map
	check(not Journal.place("ironmouth").is_empty() and Journal.region_of("ironmouth_office") == "ironmouth"
		and Journal.region_of("foundry_crucible") == "dead_foundry", "Ironmouth and the foundry are places on the Town Map")
	check((Journal.place("lanternwick").get("links", []) as Array).has("scrap_canyon"), "a road runs up the river from Lanternwick")


func battle_test() -> void:
	var db: ContentDB = main.get("content")
	var made := BattleEngine.create_battle(db, ["iron_man"], "iron_warden", {"levels": {"iron_man": 38}, "enemy_level": 40, "seed": 3})
	var s: BattleState = made["state"]
	check(s != null, "the Iron Warden battle starts")
	if s == null:
		return
	var foe := s.fighter(1)
	check(foe.plates == 3, "it starts with 3 plates")
	# Iron Man is Mind and his move isn't Power: half damage, and the armour tip once
	var ev: Array = []
	var me := s.fighter(0)
	var plain := ""
	for mid in me.moves:
		var mv := db.get_move(mid)
		if mv.stone != "power" and mv.heal == 0 and Stones.effect(mv.stone, "power") != Stones.SUPER:
			plain = mid
	if plain != "":
		var full := int(BattleEngine.damage_against(db, me, plain, foe)["damage"])
		foe.hp = foe.max_hp
		BattleEngine._use_move(s, me, plain, foe, false, ev)
		var lost := foe.max_hp - foe.hp
		check(lost <= maxi(1, full / 2) + 1 and foe.plates == 3, "a plain hit does half and leaves the plates on (%d of %d)" % [lost, full])
		var tips := ev.filter(func(e): return str(e["type"]) == "tip")
		check(tips.size() == 1, "the armour tip is said")
	# a Power hero cracks a plate off with any hit
	var made2 := BattleEngine.create_battle(db, ["hulk"], "iron_warden", {"levels": {"hulk": 37}, "enemy_level": 40, "seed": 4})
	var s2: BattleState = made2["state"]
	var hulk := s2.fighter(0)
	var foe2 := s2.fighter(1)
	ev.clear()
	BattleEngine._use_move(s2, hulk, hulk.moves[0], foe2, false, ev)
	check(foe2.plates == 2 and ev.any(func(e): return str(e["text"]).contains("plate breaks off")), "Hulk's hit cracks a plate off (%d left)" % foe2.plates)
	foe2.plates = 1
	BattleEngine._use_move(s2, hulk, hulk.moves[0], foe2, false, ev)
	check(foe2.plates == 0 and ev.any(func(e): return str(e["text"]).contains("armour is gone")), "the last plate falls")
	# the pour: every 4th turn, every 3rd once red-hot
	s2.turn = 4
	foe2.charging = false
	check(str(BattleEngine.enemy_action(s2).get("kind", "")) == "charge", "it winds up the Crucible Pour on the 4th turn")
	s2.turn = 3
	check(str(BattleEngine.enemy_action(s2).get("kind", "")) != "charge", "not on the 3rd while whole")
	foe2.phases_used.append(50)
	check(str(BattleEngine.enemy_action(s2).get("kind", "")) == "charge", "and on the 3rd once red-hot")
	# REWIND keeps plates as they were
	var c := s2.clone()
	check(c.fighter(1).plates == foe2.plates, "a copy of the battle keeps the plates")


func canyon_test() -> void:
	Story.set_flag(story, "lw_relit")
	var lw := await setup("lanternwick", "from_lagoon")
	check(lw != null, "Lanternwick opens")
	if lw == null:
		return
	var text: StoryText = lw.get("text")
	var entry := text.pick_talk("lw_marisol", lw.call("_talk_flags"))
	check(str(entry.get("to", "")) == "scrap_canyon", "once the town is relit, Marisol rows you up the river")
	var said := await face_and_use(lw, Vector2i(42, 24), "right")
	var w := await ready_at("scrap_canyon")
	check(w != null and Story.has(story, "sc_arrival_seen"), "the ferry lands at Scrap Canyon and the arrival plays")
	if w == null:
		return
	# the magnet field: west pull, back south at the west edge; the north lane carries you across
	var end := await ride(w, Vector2i(20, 25), "up")
	check(end == Vector2i(8, 25), "a west-pulling plate drags you to the edge and back out south (ended at %s)" % str(end))
	end = await ride(w, Vector2i(29, 25), "up")
	check(end == Vector2i(29, 19), "the north lane carries you across the field (ended at %s)" % str(end))
	end = await ride(w, Vector2i(33, 19), "down")
	check(end == Vector2i(33, 25), "the south lane carries you back (ended at %s)" % str(end))
	# SMASH: a hint without the Power Stone, then it breaks
	var rock := Vector2i(7, 5)
	check(w.map.is_blocked(rock), "the cracked rock blocks the nook")
	said = await face_and_use(w, Vector2i(8, 5), "left")
	check(said.contains("crack") and w.map.is_blocked(rock), "without the Power Stone it's just a cracked rock (%s)" % said)
	Story.awaken_stone(story, "power")
	said = await face_and_use(w, Vector2i(8, 5), "left")
	check(said.contains("SMASH") and not w.map.is_blocked(rock) and Story.has(story, "smashed_sc_rock_nook"), "SMASH breaks it (%s)" % said)
	Story.set_flag(story, "stone_awake_power", false)


func town_test() -> void:
	var w := await setup("ironmouth", "from_canyon")
	check(w != null and Story.has(story, "im_arrival_seen"), "Ironmouth's arrival plays")
	if w == null:
		return
	check(w.map.is_blocked(Vector2i(23, 2)), "the foundry gate is shut")
	# Big Lou's crane: over the wall and back
	await face_and_use(w, Vector2i(26, 14), "up")
	var y := await ready_at("ironmouth")
	check(y != null and y.player.cell == Vector2i(32, 10), "Big Lou swings you into the scrapyard (at %s)" % (str(y.player.cell) if y != null else "?"))
	if y == null:
		return
	check(y.npcs.has("im_hulk"), "Hulk is smashing the scrapyard")
	await face_and_use(y, Vector2i(33, 11), "left")
	var back := await ready_at("ironmouth")
	check(back != null and back.player.cell == Vector2i(26, 13), "and swings you back (at %s)" % (str(back.player.cell) if back != null else "?"))
	# Dagny: no key until Hulk is calm
	var o := await setup("ironmouth_office", "entrance")
	if o == null:
		return
	var said := await face_and_use(o, Vector2i(8, 7), "up")
	check(Story.has(story, "im_dagny_met") and not Story.has(story, "im_gate_open"), "Dagny won't open the foundry yet (%s)" % said)
	Story.set_flag(story, "hulk_trusted")
	said = await face_and_use(o, Vector2i(8, 7), "up")
	check(Story.has(story, "im_gate_open"), "once Hulk is calm, Dagny gives you the key (%s)" % said)
	var t := await setup("ironmouth", "from_office")
	check(t != null and not t.map.is_blocked(Vector2i(23, 2)) and t.npcs.has("im_jun"), "the gate is open and Jun waits in front of it")


func foundry_test() -> void:
	var w := await setup("dead_foundry", "entrance")
	check(w != null, "the Dead Foundry opens")
	if w == null:
		return
	var end := await ride(w, Vector2i(9, 22), "up")
	check(end == Vector2i(18, 13), "the west belt lane carries you to the gap in the north wall (ended at %s)" % str(end))
	end = await ride(w, Vector2i(22, 22), "up")
	check(end == Vector2i(19, 13), "so does the middle lane (ended at %s)" % str(end))
	end = await ride(w, Vector2i(31, 22), "up")
	check(end == Vector2i(34, 13), "the east lane is a dead end (ended at %s)" % str(end))
	end = await ride(w, Vector2i(18, 13), "down")
	check(end == Vector2i(18, 22), "and the belts carry you back to the walkway (ended at %s)" % str(end))
	check(w.map.is_blocked(Vector2i(18, 9)), "the stamping press blocks the corridor")
	Story.awaken_stone(story, "time")
	var said := await face_and_use(w, Vector2i(18, 10), "up")
	var still: StillThings = w.get("_still")
	check(still != null and still.is_frozen("df_press") and not w.map.is_blocked(Vector2i(18, 9)), "STILL holds the press up (%s)" % said)
	check(w.map.is_blocked(Vector2i(18, 5)), "the molten channel can't be walked")
	Story.awaken_stone(story, "space")
	await face_and_use(w, Vector2i(18, 6), "up")
	check(w.player.cell == Vector2i(18, 4), "STEP takes you over the molten ink (at %s)" % str(w.player.cell))


func warden_test() -> void:
	Story.set_flag(story, "iron_warden_defeated")
	Story.awaken_for_flag(story, "iron_warden_defeated")
	(main.get("story_session") as Dictionary)["after_scene"] = {"kind": IronScenes.WARDEN_SCENE, "lines": ["The Power Stone flares."], "stone": "power"}
	var p := await setup("foundry_crucible", "entrance")
	check(p != null and not IronScenes.waiting(main), "the Warden's fall plays at the crucible")
	if p == null:
		return
	check(not p.npcs.has(IronScenes.WARDEN), "and the Warden is gone")
	var df := await setup("dead_foundry", "entrance")
	if df != null:
		var end := await ride(df, Vector2i(10, 22), "up")
		check(end == Vector2i(10, 21), "with the Warden beaten the belts stop (ended at %s)" % str(end))
	var t := await setup("ironmouth", "from_foundry")
	check(t != null and Story.has(story, "foundry_cooled") and Story.has(story, IronScenes.BOOK_FLAG), "back in Ironmouth the furnace goes quiet and Ms. Reed's book drops out of your bag")
	check(Journal.next_step(story).get("id", "") != "", "the Journal has a next step")


## A story with every step before `upto` done (Chapters 1 to 4 for Chapter 5).
static func story_before(upto: String) -> Dictionary:
	var s := Story.new_story("Journal")
	for ch: Dictionary in Journal.data()["chapters"]:
		if str(ch["id"]) == upto:
			break
		for step: Dictionary in ch["steps"]:
			for cond in step.get("done", []):
				var c := str(cond).split("|")[0]
				if c.begins_with("visited:"):
					Story.note_visit(s, c.trim_prefix("visited:"))
				elif c.begins_with("awake:"):
					for st in ["reality", "space", "time", "soul"]:
						Story.awaken_stone(s, st)
				elif not c.begins_with("!"):
					Story.set_flag(s, c)
	return s


func journal_test() -> void:
	var s := story_before("chapter5")
	var step := Journal.next_step(s)
	check(str(step.get("id", "")) == "upriver", "after Lanternwick relights, the Journal says to ask Marisol (%s)" % str(step.get("id", "")))
	Story.set_flag(s, "im_dagny_met")
	Story.note_visit(s, "scrap_canyon")
	Story.note_visit(s, "ironmouth")
	step = Journal.next_step(s)
	check(str(step.get("id", "")) == "hulk", "after Dagny, the Journal sends you to the crane (%s)" % str(step.get("id", "")))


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
	story = Story.new_story("Ch5 QA")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete", "sable_ink_warden_defeated",
			"pagoda_cleared", "kratos_joined", "ropeway_fixed", "skystep_haven_open", "skysteps_open", "rift_warden_defeated",
			"north_rail_open", "clock_warden_defeated", "lantern_warden_defeated", "lw_arrival_seen", "lw_relit"]:
		Story.set_flag(story, f)
	for f in ["sable_ink_warden_defeated", "rift_warden_defeated", "clock_warden_defeated", "lantern_warden_defeated"]:
		Story.awaken_for_flag(story, f)
	Story.set_flag(story, "stone_awake_time", false)
	Story.set_flag(story, "stone_awake_space", false)
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	data_test()
	battle_test()
	journal_test()
	await canyon_test()
	await town_test()
	await foundry_test()
	await warden_test()
	main.queue_free()
	await process_frame
	for p in [file, file + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("chapter5_test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
