extends SceneTree
## Chapter 6 on the real screens (docs/CHAPTER6.md): Ms. Reed's book comes home, the library stairs open, the Echo
## Archive (five wings, a power each: REVEAL, STEP, SMASH, STILL, GLOW, and a lost page behind each), the white door,
## Jun, the Echo Warden's echo rules and its fall, the Mind Stone and ECHO in old places, the Journal and the Town Map.
## godot --headless --fixed-fps 120 --path . -s tests/chapter6_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"
const MAPS := ["echo_archive", "echo_stacks"]
const PAGES := {"ea_page_reveal": Vector2i(3, 21), "ea_page_step": Vector2i(4, 3), "ea_page_smash": Vector2i(21, 3),
	"ea_page_still": Vector2i(39, 3), "ea_page_glow": Vector2i(40, 21)}

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://chapter6_test_%d.json" % Time.get_ticks_usec()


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
		check(ResourceLoader.exists(m.ground_path), "%s has its ground picture" % id)
	var ea := TownMap.load_file(PATH % "echo_archive")
	# every page needs its power: with every power wall standing, none can be reached on foot
	var walls := {}
	for w: Dictionary in ea.reveal_walls:
		walls[Vector2i(int(w["x"]), int(w["y"]))] = true
	for r: Dictionary in ea.smash_rocks:
		walls[Vector2i(int(r["x"]), int(r["y"]))] = true
	for g: Dictionary in ea.step_gaps + ea.still_things:
		for c: Array in g["cells"]:
			walls[Vector2i(int(c[0]), int(c[1]))] = true
	for c: Vector2i in walls:
		ea.set_blocked(c, true)
	var start := Vector2i(21, 33)
	for pid: String in PAGES:
		var p: Vector2i = PAGES[pid]
		var keys := ea.pickups.filter(func(x: Dictionary) -> bool: return str(x["id"]) == pid)
		check(keys.size() == 1 and bool(keys[0].get("key", false)) and Vector2i(int(keys[0]["x"]), int(keys[0]["y"])) == p, "%s is a lost page at %s" % [pid, p])
		var near := false
		for d: Vector2i in TownMap.DIRS.values():
			near = near or (not ea.is_blocked(p + d) and not ea.find_path(start, p + d).is_empty())
		check(not near, "%s can't be reached without its power" % pid)
	check(ea.is_blocked(Vector2i(21, 18)) == false and ea.overlays.any(func(o: Dictionary) -> bool: return str(o.get("hide_if", "")) == "ea_door_open" and not (o.get("blocks", []) as Array).is_empty()), "the white door is an overlay that blocks until it opens")
	check(ea.glow_spots.size() == 1 and ea.is_blocked(Vector2i(33, 22)), "the dark reading room waits for GLOW")
	check(ResourceLoader.exists(str(FieldPowers.SMASH_TEXTURES.get("books", ""))), "SMASH has a fallen bookcase picture")
	# the library stairs, the Journal, the Town Map
	var lib := TownMap.load_file(PATH % "library")
	var door := lib.warps.filter(func(w: Dictionary) -> bool: return str(w.get("to", "")) == "echo_archive")
	check(door.size() == 1 and str(door[0].get("require_flag", "")) == "reed_book_returned" and lib.spawns.has("from_archive"), "the library stairs lead up once Ms. Reed has her book")
	check(not Journal.place("echo_archive").is_empty() and Journal.region_of("echo_stacks") == "echo_archive", "the Archive is a place on the Town Map")
	check(Story.WARDEN_STONES.get("echo_warden_defeated", "") == "mind", "beating the Echo Warden wakes the Mind Stone")
	# ECHO spots in old places all have something to say
	for mid in ["route1", "route1_fork", "kogane_shrine_hall", "pagoda_floor_1", "comet_hollow"]:
		var m := TownMap.load_file(PATH % mid)
		check(not m.echo_spots.is_empty(), "%s has an ECHO spot" % mid)
		for e: Dictionary in m.echo_spots:
			check(not ((text.section("echoes").get(str(e["id"]), {}) as Dictionary).get("lines", []) as Array).is_empty(), "%s remembers something" % e["id"])
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	var a: Dictionary = wild["areas"].get("echo_archive", {})
	var grass := 0
	for patch: Array in a.get("patches", []):
		for x in range(int(patch[0]), int(patch[0]) + int(patch[2])):
			for y in range(int(patch[1]), int(patch[1]) + int(patch[3])):
				if ea.is_tall_grass(Vector2i(x, y)):
					grass += 1
	check(grass >= 30, "the Archive has wild heroes in its loose pages (%d cells)" % grass)


## The polish pass (Dec 27 2026): chapter cards, the Warden name splash, Ms. Reed's storybook, songs and place sounds.
func feel_test() -> void:
	for n in range(1, 7):
		check(ResourceLoader.exists(ChapterCard.CARD % n), "Chapter %d has a painted title card" % n)
	var s := story_before("chapter5")
	check(ChapterCard.due(s) == 5, "Chapter 5's card is due the moment Chapter 4 is over")
	Story.set_flag(s, "chapter_card_5")
	check(ChapterCard.due(s) == 0, "and it plays once")
	var mid := story_before("chapter6")
	Story.set_flag(mid, "reed_book_returned")
	check(ChapterCard.due(mid) == 0, "a save already in the middle of a chapter never sees its card")
	for id in ["fc_iron_warden", "es_echo_warden"]:
		check(OverworldScreen.SPLASH.has(id), "%s gets the boss name splash like the other Wardens" % id)
	var text := StoryText.load_file()
	var reed: Array = (text.section("npcs").get("librarian", {}) as Dictionary).get("talk", [])
	var read_entry: Dictionary = reed.filter(func(t: Dictionary) -> bool: return Array(t.get("set", [])).has("reed_book_read"))[0]
	var arts := (read_entry.get("pages", []) as Array).map(func(p: Dictionary) -> String: return str(p.get("art", "")))
	check(str(read_entry.get("event", "")) == "storybook" and arts == ["star", "blank", "ring", "wake"], "Ms. Reed reads the legend as a picture book (%s)" % str(arts))
	var amb: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio/place_ambience.json"))["maps"]
	for id in ["scrap_canyon", "ironmouth", "dead_foundry", "foundry_crucible", "echo_archive", "echo_stacks"]:
		var m := TownMap.load_file(PATH % id)
		check(bool(main.call("has_music", m.music)), "%s plays its own song (%s)" % [id, m.music])
		check(amb.has(id) and ResourceLoader.exists("res://assets/ambience/places/%s.ogg" % str(amb[id]["day"])), "%s has its own place sound" % id)
		check(m.floor_sound != "", "%s's footsteps aren't grass" % id)
	for song in ["iron_warden_battle", "echo_warden_battle", "ironmouth_cooled"]:
		check(bool(main.call("has_music", song)), "the %s song is in" % song)


func battle_test() -> void:
	var db: ContentDB = main.get("content")
	var made := BattleEngine.create_battle(db, ["thor"], "echo_warden", {"levels": {"thor": 46}, "enemy_level": 48, "seed": 3})
	var s: BattleState = made["state"]
	check(s != null, "the Echo Warden battle starts")
	if s == null:
		return
	check(BattleEngine.echo_move(s) == "", "it has nothing to throw back on the first turn")
	var me := s.fighter(0)
	var mid := str(me.moves[0])
	s.echo_last = mid
	check(BattleEngine.echo_move(s) == mid, "then it throws back the move you used last turn")
	var foe := s.fighter(1)
	var ev: Array = []
	s.echo_repeat = false
	BattleEngine._use_move(s, me, mid, foe, false, ev)
	var first := foe.max_hp - foe.hp
	foe.hp = foe.max_hp
	s.echo_repeat = true
	BattleEngine._use_move(s, me, mid, foe, false, ev)
	var again := foe.max_hp - foe.hp
	check(again <= first * 0.75, "a move used twice in a row only does about half (%d then %d)" % [first, again])


func library_test() -> void:
	Story.set_flag(story, "foundry_cooled")
	Story.set_flag(story, "reed_book_found")
	var lib := await setup("library", "entrance")
	check(lib != null, "the Hopewell Library opens")
	if lib == null:
		return
	var said := await face_and_use(lib, Vector2i(12, 4), "up")
	check(Story.has(story, "reed_book_found") and lib.map.warps.any(func(w: Dictionary) -> bool: return str(w.get("to", "")) == "echo_archive"), "the stairs are in the library")
	var text: StoryText = lib.get("text")
	var entry := text.pick_talk("librarian", lib.call("_talk_flags"))
	check(Array(entry.get("set", [])).has("reed_book_returned"), "Ms. Reed takes her book back and lifts the rope")
	Story.set_flag(story, "reed_book_returned")
	lib.player.place(Vector2i(12, 4))
	lib.call("_try_step", "up")
	var ea := await ready_at("echo_archive")
	check(ea != null and Story.has(story, "ea_arrival_seen"), "up the stairs: the Echo Archive, and its first look plays (%s)" % said)


func archive_test() -> void:
	var w := await setup("echo_archive", "entrance")
	check(w != null, "the Echo Archive opens")
	if w == null:
		return
	check(w.map.is_blocked(Vector2i(21, 18)) and not w.npcs.has("ea_jun"), "the white door is shut and nobody is in front of it")
	check(w.map.is_blocked(Vector2i(5, 21)), "a shelf in the West Wing looks solid")
	var said := await face_and_use(w, Vector2i(6, 21), "left")
	check(w.map.is_blocked(Vector2i(5, 21)), "without REVEAL it stays")
	Story.awaken_stone(story, "reality")
	said = await face_and_use(w, Vector2i(6, 21), "left")
	check(not w.map.is_blocked(Vector2i(5, 21)), "REVEAL melts the ink-fake shelf (%s)" % said)
	Story.awaken_stone(story, "power")
	said = await face_and_use(w, Vector2i(21, 6), "up")
	check(not w.map.is_blocked(Vector2i(21, 5)), "SMASH moves the fallen bookcase (%s)" % said)
	Story.awaken_stone(story, "soul")
	Story.set_flag(story, LanternScenes.FLAG_GLOW)
	said = await face_and_use(w, Vector2i(32, 21), "up")
	check(Story.has(story, "ea_lamp_lit") and not w.map.is_blocked(Vector2i(33, 22)), "GLOW lights the reading lamp and the dark room opens (%s)" % said)
	# four pages already in the book, the fifth opens the door
	for pid in ["ea_page_reveal", "ea_page_step", "ea_page_smash", "ea_page_still"]:
		Story.set_flag(story, "pickup_" + pid)
	check(EchoScenes.pages_found(story) == 4, "four of five pages")
	said = await face_and_use(w, Vector2i(39, 21), "right")
	check(Story.has(story, "pickup_ea_page_glow") and Story.has(story, EchoScenes.DOOR_FLAG), "the fifth page opens the white door (%s)" % said)
	check(not w.map.is_blocked(Vector2i(21, 18)) and w.npcs.has("ea_jun"), "the door is open and Jun waits in front of it")


func warden_test() -> void:
	Story.set_flag(story, "echo_warden_defeated")
	Story.awaken_for_flag(story, "echo_warden_defeated")
	(main.get("story_session") as Dictionary)["after_scene"] = {"kind": EchoScenes.WARDEN_SCENE, "lines": ["The Mind Stone flares."], "stone": "mind"}
	var p := await setup("echo_stacks", "entrance")
	check(p != null and not EchoScenes.waiting(main), "the Warden's fall plays in the Silent Stacks")
	if p == null:
		return
	check(not p.npcs.has(EchoScenes.WARDEN) and Story.awake_stones(story).has("mind"), "the Warden is gone and the Mind Stone is awake")
	var lib := await setup("library", "entrance")
	if lib != null:
		var text: StoryText = lib.get("text")
		var entry := text.pick_talk("librarian", lib.call("_talk_flags"))
		check(Array(entry.get("set", [])).has("reed_book_read"), "Ms. Reed reads you the finished book")


func echo_test() -> void:
	var w := await setup("route1", "entrance")
	check(w != null, "Route 1 opens")
	if w == null:
		return
	var ethers := int((story.get("bag", {}) as Dictionary).get("ether", 0))
	var said := await face_and_use(w, Vector2i(8, 5), "up", 0)
	check(said.contains("First Hand") and Story.has(story, "heard_echo_route1_pedestals") and int(story["bag"].get("ether", 0)) == ethers + 1, "ECHO at the Route 1 pedestals tells the First Hand's story (%s)" % said)


## A story with every step before `upto` done (Chapters 1 to 5 for Chapter 6).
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
					for st in ["reality", "space", "time", "soul", "power"]:
						Story.awaken_stone(s, st)
				elif not c.begins_with("!"):
					Story.set_flag(s, c)
	return s


func journal_test() -> void:
	var s := story_before("chapter6")
	check(str(Journal.next_step(s).get("id", "")) == "home", "after Ironmouth cools, the Journal sends you home with the book (%s)" % str(Journal.next_step(s).get("id", "")))
	Story.set_flag(s, "reed_book_returned")
	Story.note_visit(s, "echo_archive")
	check(str(Journal.next_step(s).get("id", "")) == "pages", "in the Archive, find the five pages")
	Story.set_flag(s, "ea_door_open")
	Story.set_flag(s, "rival_jun_6_won")
	check(str(Journal.next_step(s).get("id", "")) == "warden", "then the Echo Warden")
	Story.set_flag(s, "echo_warden_defeated")
	Story.set_flag(s, "reed_book_read")
	check(str(Journal.next_step(s).get("id", "")) == "hollow", "and then Chapter 7 starts at Comet Hollow (%s)" % str(Journal.next_step(s).get("id", "")))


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
	story = Story.new_story("Ch6 QA")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete", "sable_ink_warden_defeated",
			"pagoda_cleared", "kratos_joined", "ropeway_fixed", "skystep_haven_open", "skysteps_open", "rift_warden_defeated",
			"north_rail_open", "clock_warden_defeated", "lantern_warden_defeated", "lw_arrival_seen", "lw_relit", "iron_warden_defeated",
			"im_arrival_seen", "foundry_cooled"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	data_test()
	feel_test()
	battle_test()
	journal_test()
	await library_test()
	await archive_test()
	await warden_test()
	await echo_test()
	main.queue_free()
	await process_frame
	for p in [file, file + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("chapter6_test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
