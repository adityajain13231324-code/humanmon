extends SceneTree
## Batch 9: your lead hero follows you outdoors, never blocks anything, hides when it should and has lines;
## the Humandex shows "Found:" with night/rain rules and "Seen near" for heroes you've seen but not linked.
## Godot --headless --path . --script res://tests/partner_follower_test.gd

var checks := 0
var failures := 0
var world: OverworldScreen
var main: Control


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


## Walks the player one tile (through the real fixed-tick walking) and lets the follower catch up.
func walk(dir: String) -> bool:
	var to: Vector2i = world.player.cell + TownMap.DIRS[dir]
	if world.map.is_blocked(to) or not world.map.warp_at(to).is_empty() or world.call("_occupant", to) != null:
		return false
	world.player.begin_step(dir, OverworldScreen.WALK_TICKS)
	while world.player.moving:
		world.player.advance_ticks(1)
		await process_frame
	await frames(2)
	return true


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	# --- the lines file
	var content := ContentDB.load_default()
	var lines := PartnerFollower.load_lines()
	var errs := PartnerFollower.validate(lines, content.characters.keys(), Story.MAPS)
	check(errs.is_empty(), "partner_lines.json is valid: %s" % [errs])
	for id in ["iron_man", "captain_america", "thor", "spider_man", "kratos", "goku", "batman", "black_widow", "flash", "edward_elric", "deadpool"]:
		check(lines.has(id) and not (lines[id]["any"] as Array).is_empty(), "%s has partner lines" % id)
	check(not PartnerFollower.validate({"_any": {"any": ["hi"]}, "nobody_real": {"any": ["x"]}}, content.characters.keys(), Story.MAPS).is_empty(), "an unknown hero in partner lines is an error")
	check(not PartnerFollower.validate({"_any": {"any": [""]}}, content.characters.keys(), Story.MAPS).is_empty(), "an empty partner line is an error")
	check(not PartnerFollower.validate({"_any": {"any": ["a"], "atlantis": ["b"]}}, content.characters.keys(), Story.MAPS).is_empty(), "lines for an unknown place are an error")
	var demo := {"_any": {"any": ["A"]}, "thor": {"any": ["day"], "night": ["night"], "route1": ["forest"]}}
	check(PartnerFollower.pick_line(demo, "thor", "route1", true, 0) == "forest", "a map line wins over night")
	check(PartnerFollower.pick_line(demo, "thor", "kogane_crossing", true, 0) == "night", "night line after dark")
	check(PartnerFollower.pick_line(demo, "thor", "kogane_crossing", false, 0) == "day", "general line by day")
	check(PartnerFollower.pick_line(demo, "batman", "route1", false, 0) == "A", "a hero without lines uses _any")

	# --- old saves: the partner was on by default, so a save from before gets it switched off once
	for case in [[{"partner": true}, false, "an old save with the partner on gets it switched off once"],
			[{"partner": true, "partner_v2": true}, true, "a newer save keeps the partner on if you turned it on"]]:
		var path := "user://partner_old_%d.json" % OS.get_process_id()
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"settings": case[0]}))
		f.close()
		var m: Control = load("res://scenes/boot/main.tscn").instantiate()
		m.set("save_path", path)
		root.add_child(m)
		await process_frame
		check(bool((m.get("settings") as Dictionary)["partner"]) == case[1], case[2])
		m.queue_free()
		await process_frame
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# --- in the town
	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", "user://partner_check_%d.json" % OS.get_process_id())
	main.set("wild_spawns", false)
	root.add_child(main)
	var story := Story.new_story("Pal")
	for f in ["intro_done", "start_thought"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "thor")
	story["pos"] = [30, 22]
	story["facing"] = "down"
	main.get("progress")["story"] = story
	var settings0: Dictionary = main.get("settings")
	check(not bool(settings0["partner"]), "the partner does not follow you by default (Options turns it on)")
	main.call("show_overworld")
	await create_timer(.5).timeout
	world = main.get("current")
	check(world != null and world.partner != null and not world.partner.wanted(), "by default no partner walks behind you")
	settings0["partner"] = true
	await create_timer(.3).timeout
	check(world != null and world.partner != null, "the partner is on the town map")
	if world == null or world.partner == null:
		_finish()
		return
	var p := world.partner
	check(p.lead_id() == "thor", "the partner is your lead hero")
	var trail: Array[Vector2i] = []
	for dir in ["down", "down", "right", "right", "right", "left", "left", "up", "up", "left", "right"]:
		if trail.size() >= 5:
			break
		var before := world.player.cell
		if await walk(dir):
			trail.append(before)
	check(trail.size() >= 4, "the player walked a few tiles (%d)" % trail.size())
	await frames(4)
	check(p.cell == trail[-1], "the partner stands on the tile you just left (%s vs %s)" % [p.cell, trail[-1]])
	check(p.shown > 0.9 and p.wanted(), "the partner is visible outdoors")
	check(world.call("_occupant", p.cell) == null, "the partner is not an occupant: it never blocks people, doors or warps")
	var back: Vector2i = p.cell
	var dir_back := TownMap.dir_name(back - world.player.cell)
	check(await walk(dir_back), "you can walk straight back onto the partner's tile")
	# talking
	world.player.face(TownMap.dir_name(p.cell - world.player.cell) if (p.cell - world.player.cell).length() == 1 else world.player.facing)
	if (p.cell - world.player.cell).length() == 1:
		var said := p.talk(world.player.cell, false)
		check(said.size() == 1 and str(said[0]).begins_with("Thor: "), "facing the partner gives a line with its name: %s" % [said])
	# hidden by the setting, by cutscenes and by the story
	var st: Dictionary = main.get("settings")
	st["partner"] = false
	check(not p.wanted(), "OPTIONS 'Partner follows' off hides it")
	st["partner"] = true
	world.cam_follow = false
	check(p.wanted(), "it stays with you while a story scene moves the camera")
	world.cam_follow = true
	var stand_in := Actor.new()
	stand_in.kind = "person"
	stand_in.position = p.position
	world.npcs["_stand_in"] = stand_in
	check(p.crowded() and not p.wanted(), "it steps out of the way while someone stands where it would be")
	world.npcs.erase("_stand_in")
	stand_in.free()
	check(p.wanted(), "and comes back when they move on")
	# moods
	check(p.mood() in ["music", "heart", "dots", "sweat", "moon", "smile", "sparkle"], "a mood bubble is picked: %s" % p.mood())
	for m in ["heart", "star", "sweat", "music", "moon", "smile", "flex", "sparkle"]:
		check(ResourceLoader.exists("res://assets/ui/emotes/%s.png" % p.BOND[m]), "the partner's %s bubble has its own picture" % m)
	(story.get_or_add("hp", {}) as Dictionary)[p.hero_id] = 1
	check(p.mood() == "sweat", "low HP makes it sweat")
	(story["hp"] as Dictionary).erase(p.hero_id)
	var g0 := p.growth()
	((story.get_or_add("humanmons", {}) as Dictionary).get_or_add(p.hero_id, {"level": 1, "xp": 0}) as Dictionary)["xp"] = 999
	check(p.growth() > g0, "more XP counts as growth (a flex bubble on the next map)")
	Story.set_flag(story, "partner_hidden")
	check(not p.wanted(), "the story flag partner_hidden hides it")
	story["flags"].erase("partner_hidden")
	world.player.modulate.a = 0.0
	check(not p.wanted(), "it hides while you step through a door")
	world.player.modulate.a = 1.0
	check(p.wanted(), "and comes back afterwards")
	# team order changes the partner
	(story["party"] as Array).push_front("captain_america")
	await frames(2)
	check(p.hero_id == "captain_america", "changing the team order changes the partner")
	(story["party"] as Array).pop_front()
	# indoors: no partner
	var room := TownMap.load_file("res://data/maps/house_1f.json")
	check(room.indoor, "the house is indoors")
	var old_map: TownMap = world.map
	world.map = room
	check(PartnerFollower.mount(world, Node2D.new()) == null, "no partner indoors")
	world.map = old_map
	# a jump (warp or cutscene placing you elsewhere) restarts it behind you instead of sliding across the map
	world.player.place(world.player.cell + Vector2i(0, 3))
	await frames(3)
	check(p.position.distance_to(world.player.position) <= 33.0, "after a jump the partner starts again right behind you")

	# --- Humandex: Found (with night/rain) and Seen near
	var cat := HeroCodex.catalog(content)
	var areas := JSON.parse_string(FileAccess.get_file_as_string(HeroCodex.FIELD_PATH)) as Dictionary
	for area: Dictionary in (areas["areas"] as Dictionary).values():
		for c: Dictionary in area["pool"]:
			var id := str(c["id"])
			var want := str(area["name"]) + HeroCodex.when_text(str(c.get("when", "")))
			check(cat["where"].has(id) and (cat["where"][id] as Array).has(want), "%s is listed as found at %s" % [id, want])
			check(HeroCodex.entry(id) != "", "%s has a field note from Hale" % id)
	var s2 := Story.new_story("Seen")
	Story.note_seen(s2, "batman", "Sable Ink Cave")
	Story.note_seen(s2, "batman", "North Meadow")
	check(HeroCodex.seen_near(s2, "batman") == "Sable Ink Cave", "Seen near keeps the first place you saw it")
	(s2["humanmons"] as Dictionary)["batman"] = {"level": 5, "xp": 0}
	check(HeroCodex.seen_near(s2, "batman") == "", "Seen near goes away once it is linked")
	var s3 := Story.new_story("Seen")
	Story.note_seen(s3, "flash", "Windbreak Trail")
	var cleaned := Story.clean(JSON.parse_string(JSON.stringify(s3)), content)
	check(HeroCodex.seen_near(cleaned, "flash") == "Windbreak Trail", "Seen near survives saving and loading")
	_finish()


func _finish() -> void:
	print("PARTNER FOLLOWER: %d checks, %d failures" % [checks, failures])
	if main != null:
		main.queue_free()
	quit(1 if failures > 0 else 0)
