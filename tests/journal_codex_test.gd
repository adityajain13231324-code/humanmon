extends SceneTree
## Journal, Town Map and Hero Codex: the rules (pure) and the real screens from the Esc menu.
## Run: "$G" --headless --path . -s res://tests/journal_codex_test.gd
const JOURNAL_SCREEN := preload("res://scripts/overworld/journal_screen.gd")
const WORLD_MAP := preload("res://scripts/overworld/world_map_screen.gd")
const DEX := preload("res://scripts/overworld/humandex_screen.gd")
var main: Control
var checks := 0
var failures := 0
var shots := OS.get_environment("HUMANMON_JOURNAL_SHOTS")


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", why)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func tap(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e, true)
		await process_frame
	await frames(2)


func capture(name: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))


func wait_overworld() -> OverworldScreen:
	await frames(3)
	for i in 240:
		var w := main.get("current") as OverworldScreen
		if w != null:
			if not w.busy:
				return w
			if w.dialog.active:
				await tap(KEY_Z)
		await process_frame
	check(false, "Story screen did not become ready")
	return null


func child_of(node: Node, script: Script) -> Node:
	for kid in node.get_children():
		if kid.get_script() == script:
			return kid
	return null


func rules(db: ContentDB) -> void:
	# --- the story steps
	var s := Story.new_story("Ava")
	check(Journal.next_step(s).get("id") == "wake", "a new story starts with 'say good morning to Mom'")
	Story.set_flag(s, "intro_done")
	Story.set_flag(s, "met_mom")
	check(Journal.next_step(s).get("id") == "lab", "after Mom, the next step is Hale's lab")
	Story.give_starter(s, "thor")
	check(Journal.next_step(s).get("id") == "first_win", "with a partner, the next step is the first Blot battle")
	check(Journal.fill("{hero} and {name}", s, db) == "Thor and Ava", "{hero} and {name} fill in")
	Story.set_flag(s, "first_win")
	check(Journal.next_step(s).get("where") == "route1_fork", "Goku's step points the map at the fork")
	Story.set_flag(s, "route1_spar_complete")
	check(Journal.next_step(s).get("id") == "kogane", "after Goku, go to Kogane")
	s["map"] = "kogane_mart"
	check(Journal.region_of("kogane_mart") == "kogane_crossing", "a shop counts as the town its door opens onto")
	check(Journal.region_of("bedroom") == "hopewell_town", "rooms inside rooms still find their town")
	check(Journal.next_step(s).get("id") == "spider", "standing in a Kogane shop counts as reaching Kogane")
	var steps := Journal.steps(s)
	var later := steps.filter(func(x: Dictionary) -> bool: return x["state"] == "later")
	check(later.size() == 3 and steps.filter(func(x: Dictionary) -> bool: return x["state"] == "current").size() == 1, "future steps stay hidden (no spoilers)")
	check(not steps.any(func(x: Dictionary) -> bool: return x["id"] == "kratos" and x["state"] != "later"), "Kratos's step isn't shown before the Warden")
	Story.set_flag(s, "sable_ink_warden_defeated")
	Story.awaken_for_flag(s, "sable_ink_warden_defeated")
	check(Journal.next_step(s).get("id") == "spider", "steps done out of order still leave the earliest one next")
	Story.set_flag(s, "spider_man_trusted")
	check(Journal.next_step(s).get("id") == "kratos", "after the Warden and Spider-Man, Kratos waits")
	Story.set_flag(s, "kratos_joined")
	var last := Journal.next_step(s)
	check(last.get("id") == "windline" and not bool(last.get("end", false)), "the last step of Chapter 1 points at Windline Ridge")
	Story.set_flag(s, "pagoda_cleared")
	check(Journal.chapter(s).get("id") == "chapter2" and Journal.next_step(s).get("id") == "letter", "clearing the Pagoda starts Chapter 2 at the ropeway")
	Story.set_flag(s, "rift_warden_defeated")
	check(Journal.chapter(s).get("id") == "chapter3" and Journal.next_step(s).get("id") == "kenta", "beating the Rift Warden starts Chapter 3 with Kenta")

	# --- conditions
	check(Journal.check(s, "awake:1") and not Journal.check(s, "awake:2"), "awake:<n> counts awakened Stones")
	check(Journal.check(s, "nope|kratos_joined") and Journal.check(s, "!nope"), "'|' and '!' conditions")
	# --- visited, with old saves filled in from flags
	var old := {"flags": {"has_starter": true, "sable_ink_warden_defeated": true}, "map": "center"}
	var v := Journal.visited(old)
	check(v.has("hopewell_town") and v.has("sable_ink_cave") and v.has("route1_fork") and not v.has("kogane_crossing"), "old saves get visited areas from their flags")
	var fresh := Story.new_story("Bo")
	Story.note_visit(fresh, "windline_ridge")
	Story.note_visit(fresh, "not_a_map")
	check(fresh["visited"] == ["windline_ridge"], "note_visit keeps real maps only, once")
	var cleaned := Story.clean({"name": "Bo", "visited": ["route1", 5, "fake", "route1"]}, db)
	check(cleaned.get("visited", []) == ["route1"], "saves keep a clean visited list")
	# --- side quests
	var q := Journal.side_quests(s)
	var comet := q.filter(func(x: Dictionary) -> bool: return x["id"] == "comet")
	check(comet.size() == 1 and not comet[0]["done"] and comet[0]["where"] == "comet_hollow", "Comet Hollow quest is open and points west")
	Story.set_flag(s, "comet_hollow_seen")
	Story.set_flag(s, "comet_hollow_linked")
	comet = Journal.side_quests(s).filter(func(x: Dictionary) -> bool: return x["id"] == "comet")
	check(comet[0]["progress"] == 2 and comet[0]["where"] == "kogane_crossing", "the quest moves on to Ayame in Kogane")
	check(not Journal.side_quests(Story.new_story("Cy")).any(func(x: Dictionary) -> bool: return x["id"] == "dojo"), "the dojo quest waits until you reach Kogane")
	# --- every 'where' and link is a real place, every condition flag spelled sensibly
	for ch: Dictionary in Journal.data()["chapters"]:
		for step: Dictionary in ch["steps"]:
			check(str(step.get("where", "")) == "" or not Journal.place(str(step["where"])).is_empty(), "step %s points at a real place" % step["id"])
	for p: Dictionary in Journal.places():
		for to in p.get("links", []):
			check(not Journal.place(str(to)).is_empty(), "map road %s -> %s goes somewhere" % [p["id"], to])
		check(p.has("locked") or Story.MAPS.has(str(p["id"])), "map place %s is a real map" % p["id"])
		if p.has("world"):   # off the painted board (Chapter 4 on): a spot on the world canvas instead
			check(Rect2(Vector2.ZERO, WORLD_MAP.WORLD).grow(-24).has_point(WORLD_MAP.world_pos(p)), "map place %s sits on the world canvas" % p["id"])
			continue
		var land: Rect2 = WORLD_MAP.BOARD.grow(-8)
		var at := Vector2(float(p["pos"][0]), float(p["pos"][1]))
		check(land.grow(-12).has_point(at) and at.y + 36.0 <= land.end.y + 8.0, "map pin %s sits on the board with room for its name" % p["id"])
	check(ResourceLoader.exists(WORLD_MAP.PAINTED) and (load(WORLD_MAP.PAINTED) as Texture2D).get_size() == WORLD_MAP.BOARD.grow(-8).size, "the painted Town Map fills the board exactly")
	# --- Hero Codex
	var cat := HeroCodex.catalog(db)
	check((cat["ids"] as Array).size() == 57, "the Humandex lists the 57 Story Humanmons (10 + the 5 Bamboo Grove heroes + Minato from the Pagoda + Boba Fett and Loki on the Skysteps + Dio, Hulk, Darth Vader, Aerith and Goku in Chapter 3 + the 34 new wild heroes and villains)")
	for id: String in cat["ids"]:
		check(HeroCodex.entry(id) != "", "%s has Prof. Hale's field notes" % db.get_character(id).name)
	var c := Story.new_story("Di")
	Story.give_starter(c, "iron_man")
	check(HeroCodex.claim_rewards(c, db).is_empty(), "no reward with only one Humanmon")
	var before := int(c["bag"].get("big_potion", 0))
	Story.recruit(c, "flash", 5)
	Story.recruit(c, "batman", 5)
	var notes := HeroCodex.claim_rewards(c, db)
	check(notes.size() == 1 and int(c["bag"].get("big_potion", 0)) == before + 2 and Story.has(c, "codex_reward_3"), "linking 3 sends two Big Potions")
	check(HeroCodex.claim_rewards(c, db).is_empty(), "a reward is only sent once")
	check(int(HeroCodex.next_reward(c, db).get("goal", 0)) == 6, "the next reward is at 6")
	for id: String in cat["ids"]:
		Story.recruit(c, id, 5)
	notes = HeroCodex.claim_rewards(c, db)
	check(notes.size() == 2 and HeroCodex.next_reward(c, db).is_empty(), "linking all sends the last two rewards at once")
	check(Journal.side_quests(c).any(func(x: Dictionary) -> bool: return x["id"] == "codex" and x["done"]), "Hale's research quest completes with the rewards")


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		root.unfocusable = true
	main = load("res://scenes/boot/main.tscn").instantiate()
	var path := "user://journal_codex_%d.json" % OS.get_process_id()
	main.set("save_path", path)
	main.set("wild_spawns", false)
	root.add_child(main)
	(main.get("settings") as Dictionary)["text_speed"] = "instant"
	await frames(3)
	var db: ContentDB = main.get("content")
	rules(db)
	# --- the real screens
	main.call("begin_story", "Ava")
	var story: Dictionary = main.get("progress")["story"]
	Story.set_flag(story, "start_thought")
	Story.set_flag(story, "intro_done")
	Story.give_starter(story, "iron_man")
	Story.set_flag(story, "first_win")
	Story.recruit(story, "flash", 5)
	Story.recruit(story, "batman", 5)
	main.call("save_now")
	var w := await wait_overworld()
	if w == null:
		_finish(path)
		return
	check((story.get("visited", []) as Array).has(str(story["map"])), "walking onto a map records the visit")
	await tap(KEY_ESCAPE)
	check(w.menu != null and PauseMenu.ITEMS[1] == "JOURNAL", "JOURNAL sits under GAUNTLET in the Esc menu")
	var last: Rect2 = w.menu.call("_item_rect", PauseMenu.ITEMS.size() - 1)
	check(last.end.y <= PauseMenu.LIST.end.y - 4, "all ten menu rows fit inside the panel")
	await tap(KEY_DOWN)
	await tap(KEY_Z)
	var j: Control = child_of(w.menu, JOURNAL_SCREEN)
	check(j != null and bool(w.menu.get("_journal_open")), "Z on JOURNAL opens the Journal")
	if j == null:
		_finish(path)
		return
	check(str(j.get("_next").get("id", "")) == "goku", "the Journal's NEXT line is Goku's step")
	await capture("journal")
	await tap(KEY_DOWN)
	check(int(j.get("index")) == 1, "Down picks the first side quest")
	await tap(KEY_UP)
	await tap(KEY_M)
	var m: Control = child_of(j, WORLD_MAP)
	check(m != null and str(m.get("selected")) == "route1_fork", "M opens the Town Map on the next step's place")
	if m != null:
		check(str(m.get("_here")) == "hopewell_town" and str(m.get("_goal")) == "route1_fork", "the map knows where you are and where to go")
		await capture("town_map")
		await tap(KEY_DOWN)
		check(str(m.get("selected")) == "route1", "Down walks the map cursor south along the road")
		await tap(KEY_LEFT)
		await tap(KEY_DOWN)
		check(str(m.get("selected")) == "comet_hollow" or str(m.get("selected")) == "hopewell_town", "the cursor reaches the south-west")
		await tap(KEY_ESCAPE)
		await frames(2)
		check(child_of(j, WORLD_MAP) == null and is_instance_valid(j) and j.visible, "Esc closes the map back to the Journal")
	await tap(KEY_ESCAPE)
	await frames(2)
	check(child_of(w.menu, JOURNAL_SCREEN) == null and not bool(w.menu.get("_journal_open")), "Esc closes the Journal back to the menu")
	# --- the Town Map in the bag
	for _i in PauseMenu.ITEMS.find("BAG") - 1:
		await tap(KEY_DOWN)
	check(PauseMenu.ITEMS[w.menu.index] == "BAG", "cursor on BAG")
	await tap(KEY_Z)
	w.menu.call("_set_pocket", 2)
	await frames(2)
	var keys: Array = w.menu.call("_pocket_items")
	check(keys.has("town_map"), "the Town Map is a key item once you have a partner")
	w.menu.set("_sub", keys.find("town_map"))
	check(bool(w.menu.call("_bag_can_use")), "the Town Map can be opened from the bag")
	await capture("bag_town_map")
	await tap(KEY_Z)
	await frames(2)
	m = child_of(w.menu, WORLD_MAP)
	check(m != null and str(m.get("selected")) == "hopewell_town", "opening it from the bag starts where you are")
	if m != null:
		await tap(KEY_ESCAPE)
		await frames(2)
	await tap(KEY_ESCAPE)
	await frames(2)
	# --- the Humandex: Hale's parcel and field notes
	for _i in posmod(PauseMenu.ITEMS.find("DEX") - w.menu.index, PauseMenu.ITEMS.size()):
		await tap(KEY_DOWN)
	var potions := int(story["bag"].get("big_potion", 0))
	await tap(KEY_Z)
	var dex: Control = child_of(w.menu, DEX)
	check(dex != null, "HUMANDEX opens")
	if dex != null:
		check((dex.get("_hale_notes") as Array).size() == 1 and int(story["bag"].get("big_potion", 0)) == potions + 2, "opening the Humandex with 3 linked delivers Hale's parcel")
		await capture("humandex_parcel")
		await tap(KEY_Z)
		check(bool(dex.get("_notes_page")), "Z shows the field notes page")
		await capture("humandex_notes")
		await tap(KEY_ESCAPE)
	_finish(path)


func _finish(path: String) -> void:
	print("JOURNAL + CODEX: %d checks, %d failures" % [checks, failures])
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	main.queue_free()
	quit(1 if failures > 0 else 0)
