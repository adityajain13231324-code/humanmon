extends SceneTree
## Wild heroes: the time/weather rule, the data, and the three moods on a real map (shy, sleepy, proud).
## Run: Godot --headless --path . -s res://tests/wild_moods_test.gd
const WILD := "res://data/story/wild_humanmons.json"
## ideas.txt: Hopewell's bushes stay original-cast only.
const HOPEWELL_ALLOWED := ["spider_man", "black_widow", "flash", "edward_elric", "batman", "deadpool", "iron_man", "captain_america", "thor"]
var main: Control
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", why)


func wait(sec: float) -> void:
	await create_timer(sec).timeout


func rules() -> void:
	check(WildRules.fits_now({"id": "a"}, true, "clear"), "a plain entry appears any time")
	check(WildRules.fits_now({"when": "night"}, true, "clear") and not WildRules.fits_now({"when": "night"}, false, "clear"), "night-only heroes wait for dark")
	check(WildRules.fits_now({"when": "day"}, false, "rain") and not WildRules.fits_now({"when": "day"}, true, "rain"), "day-only heroes leave at night")
	check(WildRules.fits_now({"when": "rain"}, false, "storm") and WildRules.fits_now({"when": "rain"}, true, "rain") and not WildRules.fits_now({"when": "rain"}, false, "cloudy"), "rain heroes come out in rain or storms")
	check(not WildRules.fits_now({"mood": "sleepy"}, false, "clear") and WildRules.fits_now({"mood": "sleepy"}, true, "clear"), "sleepy heroes nap at night only")
	var pool := [{"id": "a", "weight": 5}, {"id": "b", "weight": 5, "when": "night"}, {"id": "c", "weight": 5}]
	var day := WildRules.eligible(pool, ["c"], [], false, "clear")
	check(day.size() == 1 and day[0]["id"] == "a", "eligible skips your team and the wrong time")
	check(WildRules.eligible(pool, [], ["a"], true, "clear").size() == 2, "eligible skips heroes already out")
	check(WildRules.pick(pool, 1)["id"] == "a" and WildRules.pick(pool, 6)["id"] == "b" and WildRules.pick(pool, 15)["id"] == "c", "weighted pick follows the weights")
	check(WildRules.sees_you_coming(Vector2i(5, 5), Vector2i(3, 5), Vector2i.RIGHT), "a shy hero sees you walking straight at it")
	check(not WildRules.sees_you_coming(Vector2i(5, 5), Vector2i(3, 5), Vector2i.LEFT), "...but not when you face away")
	check(not WildRules.sees_you_coming(Vector2i(5, 3), Vector2i(3, 5), Vector2i.RIGHT), "...or come from the side")
	check(not WildRules.sees_you_coming(Vector2i(9, 5), Vector2i(3, 5), Vector2i.RIGHT), "...or are far away")


func data() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WILD))
	var content: ContentDB = main.get("content")
	var errors := WildRules.validate(d["areas"], content.characters.keys())
	check(errors.is_empty(), "wild data is valid: %s" % [errors])
	for aid in d["areas"]:
		var area: Dictionary = d["areas"][aid]
		var shapes := {"rare": 0, "time": 0}
		for p in area["pool"]:
			var id := str(p["id"])
			check((d["lines"] as Dictionary).has(id), "%s: %s has its appear/escape/caught lines" % [aid, id])
			check(content.get_character(id).sheet != "", "%s: %s has battle art to stand in the grass" % [aid, id])
			check(content.get_character(id).kind == "humanmon", "%s: %s is a Humanmon, so a Stone can catch it" % [aid, id])
			check(WildRules.fits_now(p, false, "clear") or WildRules.fits_now(p, true, "clear") or WildRules.fits_now(p, false, "rain"), "%s: %s can come out at some time or weather" % [aid, id])
			check(HeroCodex.entry(id) != "", "%s: %s has Prof. Hale's Humandex notes" % [aid, id])
			if int(p.get("weight", 1)) <= 3:
				shapes["rare"] += 1
			if str(area["map"]) == Story.TOWN:
				check(HOPEWELL_ALLOWED.has(id), "Hopewell stays original-cast only: %s" % id)
		check(int(shapes["rare"]) >= 1, "%s has a rare hero" % aid)
		check(Story.MAPS.has(str(area["map"])), "%s: its map %s is a Story map" % [aid, area["map"]])
		var m := TownMap.load_file("res://data/maps/%s.json" % area["map"]) if Story.MAPS.has(str(area["map"])) else null
		var home := 0
		if m != null:
			for y in m.height:
				for x in m.width:
					var c := Vector2i(x, y)
					var in_patch: bool = (area.get("patches", []) as Array).any(func(r: Array) -> bool: return Rect2i(r[0], r[1], r[2], r[3]).has_point(c))
					if not m.is_blocked(c) and (m.is_tall_grass(c) if not area.has("patches") else in_patch):
						home += 1
		check(home >= int(area.get("max_out", 2)) * 4, "%s: enough open tall grass for %d heroes at once (%d cells)" % [aid, int(area.get("max_out", 2)), home])
		for p in area["pool"]:
			check(not ["spider_man", "kratos"].has(str(p["id"])), "%s: trust heroes are earned, never wild (%s)" % [aid, p["id"]])


func load_route(pos: Vector2i) -> OverworldScreen:
	var story := Story.new_story("Max")
	for f in ["intro_done", "start_thought", "met_mom", "route1_spar_complete", "seen_wild"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "captain_america")
	story["map"] = "route1"
	story["pos"] = [pos.x, pos.y]
	story["facing"] = "right"
	var progress := Progression.new_progress(main.get("content"))
	progress["story"] = story
	main.set("progress", progress)
	main.call("_reset_story_session")
	main.call("show_overworld")
	for i in 120:
		await process_frame
		var w := main.get("current") as OverworldScreen
		if w != null and not w.busy and w.player != null:
			return w
	check(false, "route 1 opened")
	return null


func clear(w: OverworldScreen) -> void:
	for a in w.wilds.values():
		w._remove_wild(a, false)
	await process_frame


func live() -> void:
	var w := await load_route(Vector2i(10, 20))
	if w == null:
		return
	# more heroes out at once: Route 1 fills up to its max_out
	var max_out := int(w._wild_area.get("max_out", 1))
	check(max_out >= 3, "Route 1 has room for 3 wild heroes at once")
	for i in max_out + 2:
		w._spawn_wild()
	check(w.wilds.size() == max_out, "the spawner stops at max_out (%d of %d)" % [w.wilds.size(), max_out])
	var ids := {}
	for a: Actor in w.wilds.values():
		ids[str(a.data["id"])] = true
	check(ids.size() == w.wilds.size(), "no hero is out twice")
	await clear(w)
	# find a grass tile with walkable ground two tiles to its left and room to run on the right
	var spot := Vector2i(-1, -1)
	for c: Vector2i in w._wild_cells:
		var stand := c - Vector2i(2, 0)
		if not w.map.is_blocked(stand) and not w.map.is_blocked(stand + Vector2i(1, 0)) and w._wild_cells.has(c + Vector2i(1, 0)) and w._wild_cells.has(c + Vector2i(2, 0)):
			spot = c
			break
	check(spot.x >= 0, "found a test spot in Route 1's grass")
	if spot.x < 0:
		return
	w = await load_route(spot - Vector2i(2, 0))
	if w == null:
		return
	await clear(w)
	w.player.face("right")
	# shy: walking straight at it makes it step away
	var shy := w.spawn_wild_at("flash", spot, 5, "shy")
	check(shy != null, "a shy hero can be placed")
	shy.sprite.modulate.a = 1.0
	w._wild_moods()
	await wait(0.6)
	check(shy.cell != spot and (shy.cell - w.player.cell).length() > 2.0, "the shy hero slips away when you walk straight at it")
	await clear(w)
	# ...even while you're mid-step (holding the arrow key)
	var shy2 := w.spawn_wild_at("black_widow", spot, 5, "shy")
	shy2.sprite.modulate.a = 1.0
	w.player.moving = true
	w._wild_moods()
	w.player.moving = false
	await wait(0.6)
	check(shy2.cell != spot, "the shy hero also notices you while you're walking")
	await clear(w)
	# sleepy: it naps and stays put
	var sleepy := w.spawn_wild_at("edward_elric", spot, 5, "sleepy")
	sleepy.sprite.modulate.a = 1.0
	for i in 5:
		w._wild_wander(sleepy)
	w._wild_moods()
	await wait(0.3)
	check(sleepy.cell == spot, "the sleepy hero stays where it naps")
	await clear(w)
	# proud: it marches up and starts the battle itself
	var proud := w.spawn_wild_at("deadpool", spot + Vector2i(1, 0), 5, "proud")
	proud.sprite.modulate.a = 1.0
	w._wild_moods()
	var until := Time.get_ticks_msec() + 10000
	var opened := false
	while Time.get_ticks_msec() < until:
		var c: Control = main.get("current")
		if c != null and c.get_script().resource_path == "res://scripts/ui/battle_screen.gd":
			opened = true
			break
		await process_frame
	check(opened, "the proud hero walks up and starts the battle")


func _run() -> void:
	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", "user://wild_moods_%d.json" % OS.get_process_id())
	main.set("wild_spawns", false)
	root.add_child(main)
	var s: Dictionary = main.get("settings")
	s["text_speed"] = "instant"
	for k in ["music_vol", "sfx_vol", "ambience_vol", "master_vol"]:
		if s.has(k):
			s[k] = 0
	await process_frame
	rules()
	data()
	await live()
	print("WILD MOODS: checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
