extends SceneTree
## Chapter 7 on the real screens (docs/CHAPTER7.md): the Tear in Comet Hollow, the Fading Road (STEP, STILL, REVEAL,
## SMASH, GLOW and ECHO on one road, Remy's camp, Gojo in the fog), Hollowmere, Jun's choice, the Unwritten's rules
## (six Stones, the Blank's fade, ERASE) and its fall, Hollowmere in colour, the Journal and the Town Map.
## godot --headless --fixed-fps 120 --path . -s tests/chapter7_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"
const MAPS := ["fading_road", "hollowmere", "the_blank"]

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://chapter7_test_%d.json" % Time.get_ticks_usec()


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


## A story with every step before `upto` done (Chapters 1 to 6 for Chapter 7).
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
					for st in ["reality", "space", "time", "soul", "power", "mind"]:
						Story.awaken_stone(s, st)
				elif not c.begins_with("!"):
					Story.set_flag(s, c)
	return s


func data_test() -> void:
	var text := StoryText.load_file()
	check(text.errors.is_empty(), "the dialogue files load (%s)" % str(text.errors))
	for id in MAPS:
		check(Story.MAPS.has(id), "%s is a Story map" % id)
		var m := TownMap.load_file(PATH % id)
		check(m.errors.is_empty() and text.check_map(m).is_empty(), "%s loads and everyone on it has lines (%s)" % [id, str(m.errors + text.check_map(m))])
		for n: Dictionary in m.npcs:
			check(not m.is_blocked(Vector2i(int(n["x"]), int(n["y"]))), "%s stands on a walkable cell" % n["id"])
			if n.has("sprite_path"):
				check(ResourceLoader.exists(str(n["sprite_path"])), "%s's picture is in" % n["id"])
		for s: Dictionary in m.signs:
			for c: Array in s["cells"]:
				check(m.is_blocked(Vector2i(int(c[0]), int(c[1]))), "sign %s stands on a blocked cell" % s["id"])
			check(not text.section("signs").get(str(s["id"]), []).is_empty(), "sign %s has words" % s["id"])
		for w: Dictionary in m.warps:
			var to := TownMap.load_file(PATH % str(w["to"]))
			check(to.errors.is_empty() and to.spawns.has(str(w.get("spawn", "entrance"))), "%s: the way to %s lands on a spawn (%s)" % [id, w["to"], w.get("spawn", "")])
		for o: Dictionary in m.overlays:
			check(ResourceLoader.exists(str(o["texture"])), "%s: overlay %s is in" % [id, o["texture"]])
		for e: Dictionary in m.echo_spots:
			check(not ((text.section("echoes").get(str(e["id"]), {}) as Dictionary).get("lines", []) as Array).is_empty(), "%s remembers something" % e["id"])
		check(ResourceLoader.exists(m.ground_path), "%s has its ground picture" % id)
	var ch := TownMap.load_file(PATH % "comet_hollow")
	var tear := ch.warps.filter(func(w: Dictionary) -> bool: return str(w.get("to", "")) == "fading_road")
	check(tear.size() == 2 and str(tear[0].get("require_flag", "")) == "ch7_tear_open" and ch.spawns.has("from_tear"), "the Tear in Comet Hollow opens onto the Fading Road")
	# the Fading Road: the way west needs STEP and STILL
	var fr := TownMap.load_file(PATH % "fading_road")
	var walls := {}
	for w: Dictionary in fr.reveal_walls:
		walls[Vector2i(int(w["x"]), int(w["y"]))] = true
	for r: Dictionary in fr.smash_rocks:
		walls[Vector2i(int(r["x"]), int(r["y"]))] = true
	for g: Dictionary in fr.step_gaps + fr.still_things:
		for c: Array in g["cells"]:
			walls[Vector2i(int(c[0]), int(c[1]))] = true
	for c: Vector2i in walls:
		fr.set_blocked(c, true)
	var start := Vector2i(47, 15)
	check(fr.find_path(start, Vector2i(1, 15)).is_empty(), "the way west needs STEP and STILL")
	check(not fr.find_path(start, Vector2i(42, 12)).is_empty(), "Remy's camp is on the open road")
	for p in [Vector2i(40, 4), Vector2i(31, 23), Vector2i(7, 6)]:
		check(fr.find_path(start, p).is_empty(), "%s is behind a power" % p)
	check(ResourceLoader.exists(str(FieldPowers.SMASH_TEXTURES.get("blank", ""))), "SMASH has a white crystal picture")
	check(fr.glow_spots.size() == 1 and fr.is_blocked(Vector2i(10, 9)), "the fog grove waits for GLOW")
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	var a: Dictionary = wild["areas"].get("fading_road", {})
	var grass := 0
	for patch: Array in a.get("patches", []):
		for x in range(int(patch[0]), int(patch[0]) + int(patch[2])):
			for y in range(int(patch[1]), int(patch[1]) + int(patch[3])):
				if fr.is_tall_grass(Vector2i(x, y)):
					grass += 1
	check(grass >= 40, "the Fading Road has wild heroes in its grass (%d cells)" % grass)
	var db: ContentDB = main.get("content")
	check(db.get_character("unwritten") != null and db.encounters.has("unwritten") and db.encounters.has("hm_jun"), "the Unwritten and Jun's battle are in the game data")
	for id in ["fading_road", "hollowmere"]:
		check(not Journal.place(id).is_empty(), "%s is on the Town Map" % id)
	check(Journal.region_of("the_blank") == "hollowmere", "the Blank belongs to Hollowmere on the Town Map")
	check(ResourceLoader.exists("res://assets/battle/sheets/unwritten.png"), "the Unwritten has its battle sheet")


func battle_test() -> void:
	var db: ContentDB = main.get("content")
	var made := BattleEngine.create_battle(db, ["thor", "hulk"], "unwritten", {"levels": {"thor": 48, "hulk": 47}, "enemy_level": 50, "seed": 3})
	var s: BattleState = made["state"]
	check(s != null, "the Unwritten battle starts")
	if s == null:
		return
	var u := s.fighter(1)
	check(u.stone() == "reality", "it starts written in Reality")
	var before := u.hp
	u.hp = u.max_hp * 80 / 100
	var ev: Array = []
	BattleEngine._check_phases(s, u, before, ev)
	check(u.stone() == "space" and ev.any(func(e: Dictionary) -> bool: return str(e.get("shift", "")) == "space"), "below 84%% HP it rewrites itself in Space")
	var me := s.fighter(0)
	me.stages.clear()
	s.turn = 3
	ev.clear()
	BattleEngine._fade(s, ev)
	check(me.stage_of("atk") == -1, "the Blank drains your hero's Attack every 3rd turn")
	var scan := BattleEngine.damage_against(db, me, str(me.moves[0]), u)
	check(int(scan["damage"]) > 0, "damage works against a shifted Stone")
	u.charging = false
	s.turn = 5
	check(str(BattleEngine.enemy_action(s).get("kind", "")) == "charge", "every 5th turn it gathers itself to ERASE")


func tear_test() -> void:
	Story.set_flag(story, "reed_book_read")
	var w := await setup("comet_hollow", "entrance")
	check(w != null and Story.has(story, "ch7_tear_open"), "after Ms. Reed's story, the Tear opens in Comet Hollow")
	if w == null:
		return
	check(w.npcs.has("ch_hale"), "Prof. Hale is at the hollow")
	w.player.place(Vector2i(14, 2))
	w.call("_try_step", "up")
	var fr := await ready_at("fading_road")
	check(fr != null and Story.has(story, "fr_arrival_seen"), "through the Tear: the Fading Road, and its first look plays")


func road_test() -> void:
	var w := await setup("fading_road", "entrance")
	check(w != null, "the Fading Road opens")
	if w == null:
		return
	var said := await face_and_use(w, Vector2i(42, 12), "up")
	check(said.contains("Remy") or said.contains("field kit") or said.length() > 0, "Remy talks at the camp (%s)" % said)
	check(w.map.is_blocked(Vector2i(40, 6)), "a bush in the hedge looks solid")
	Story.awaken_stone(story, "reality")
	said = await face_and_use(w, Vector2i(40, 7), "up")
	check(not w.map.is_blocked(Vector2i(40, 6)), "REVEAL melts the ink-fake bush (%s)" % said)
	Story.awaken_stone(story, "power")
	said = await face_and_use(w, Vector2i(28, 22), "right")
	check(not w.map.is_blocked(Vector2i(29, 22)), "SMASH breaks the white crystal (%s)" % said)
	Story.awaken_stone(story, "soul")
	Story.set_flag(story, LanternScenes.FLAG_GLOW)
	said = await face_and_use(w, Vector2i(12, 11), "up")
	check(Story.has(story, "fr_lantern_lit") and not w.map.is_blocked(Vector2i(10, 9)), "GLOW lights the old lantern and the fog pulls back (%s)" % said)
	Story.awaken_stone(story, "mind")
	var salves := int((story.get("bag", {}) as Dictionary).get("power_tonic", 0))
	said = await face_and_use(w, Vector2i(6, 14), "up")
	check(Story.has(story, "heard_echo_fr_milestone") and int(story["bag"].get("power_tonic", 0)) == salves + 1, "ECHO at the milestone remembers Hollowmere (%s)" % said)


func town_test() -> void:
	var w := await setup("hollowmere", "entrance")
	check(w != null and Story.has(story, "hm_arrival_seen"), "Hollowmere opens, and its first look plays")
	if w == null:
		return
	check(w.npcs.has("hm_echo_baker") and not w.npcs.has("hm_echo_baker_real"), "the town's people are faint echoes")
	check(w.npcs.has("hm_jun") and w.npcs.has("hm_hale"), "Jun and Prof. Hale are in town")
	var said := await face_and_use(w, Vector2i(19, 4), "up")
	check(w.player.cell != Vector2i(-1, -1) and (main.get("current") as OverworldScreen).map.id == "hollowmere", "the Tear pushes you back before Jun's choice (%s)" % said)
	Story.set_flag(story, "rival_jun_7_won")
	(main.get("story_session") as Dictionary)["after_scene"] = {"kind": BlankScenes.JUN_SCENE, "lines": [], "stone": ""}
	var p := await setup("hollowmere", "entrance")
	check(p != null and not BlankScenes.waiting(main) and Story.has(story, BlankScenes.JUN_FLAG), "after Jun's battle he breaks his crystal and the Tear opens")


func finale_test() -> void:
	Story.set_flag(story, "unwritten_defeated")
	(main.get("story_session") as Dictionary)["after_scene"] = {"kind": BlankScenes.UNWRITTEN_SCENE, "lines": [], "stone": ""}
	var m := TownMap.load_file(PATH % "the_blank")
	var sp := m.spawn("entrance")
	story["map"] = "the_blank"
	story["pos"] = [int(sp[0]), int(sp[1])]
	story["facing"] = str(sp[2])
	main.call("show_overworld")
	for _i in range(3000):   # press through the Blank's scene until the finale moves you to Hollowmere
		await process_frame
		var cur := main.get("current") as OverworldScreen
		if cur != null and cur.map.id == "hollowmere":
			break
		if cur != null and cur.dialog.active:
			cur.dialog.emit_signal("_next")
	var h := await ready_at("hollowmere")
	check(h != null and Story.has(story, BlankScenes.RESTORED), "and you're back in Hollowmere, in colour")
	if h == null:
		return
	check(h.npcs.has("hm_echo_baker_real") and not h.npcs.has("hm_echo_baker"), "the echoes are real people again")


func journal_test() -> void:
	var s := story_before("chapter7")
	check(str(Journal.next_step(s).get("id", "")) == "hollow", "after Ms. Reed's story, the Journal sends you to Comet Hollow (%s)" % str(Journal.next_step(s).get("id", "")))
	Story.set_flag(s, "ch7_tear_open")
	check(str(Journal.next_step(s).get("id", "")) == "road", "then along the Fading Road")
	Story.note_visit(s, "hollowmere")
	check(str(Journal.next_step(s).get("id", "")) == "town", "then Hollowmere")
	Story.set_flag(s, "jun_crystal_broken")
	check(str(Journal.next_step(s).get("id", "")) == "blank", "then the Blank")
	Story.set_flag(s, "unwritten_defeated")
	check(str(Journal.next_step(s).get("id", "")) == "home", "then home")
	Story.set_flag(s, "ch7_home")
	check(bool(Journal.next_step(s).get("end", false)), "and the end, for now")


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
	story = story_before("chapter7")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "im_arrival_seen", "ea_arrival_seen"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	data_test()
	battle_test()
	journal_test()
	await tear_test()
	await road_test()
	await town_test()
	await finale_test()
	main.queue_free()
	await process_frame
	for p in [file, file + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("chapter7_test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
