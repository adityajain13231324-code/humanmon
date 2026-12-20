extends SceneTree
## RIFT travel: after the Rift Warden, the Town Map takes you straight to any place you've been to.
## The rules (scripts/game/rift_travel.gd), every place's landing spot, and the real trip from the Esc menu's map.
## Run: "$G" --headless --path . -s res://tests/rift_travel_test.gd
const RIFT := preload("res://scripts/game/rift_travel.gd")
const WORLD_MAP := preload("res://scripts/overworld/world_map_screen.gd")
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


func wait_overworld(on_map := "") -> OverworldScreen:
	await frames(3)
	for i in 600:
		var w := main.get("current") as OverworldScreen
		if w != null and (on_map == "" or (w.map != null and w.map.id == on_map)):
			if not w.busy:
				return w
			if w.dialog != null and w.dialog.active:
				await tap(KEY_Z)
		await process_frame
	check(false, "Story screen did not become ready" + ("" if on_map == "" else " on " + on_map))
	return null


func child_of(node: Node, script: Script) -> Node:
	if node == null:
		return null
	for kid in node.get_children():
		if kid.get_script() == script:
			return kid
	return null


func rules() -> void:
	var fresh := {"flags": {}, "visited": ["hopewell_town", "route1", "kogane_crossing"], "map": "route1"}
	check(not RIFT.unlocked(fresh), "the Rift is shut before the Rift Warden")
	check(RIFT.targets(fresh, "route1").is_empty(), "no Rift trips before the Rift Warden")
	check(RIFT.blocked_reason(fresh, "route1", "kogane_crossing").contains("Rift Warden"), "the reason names the Rift Warden")
	var s := fresh.duplicate(true)
	Story.set_flag(s, RIFT.UNLOCK_FLAG)
	check(RIFT.unlocked(s), "beating the Rift Warden opens the Rift")
	var t := RIFT.targets(s, "route1")
	check(t.has("hopewell_town") and t.has("kogane_crossing"), "places you've been to are targets: %s" % str(t))
	check(not t.has("route1"), "not the map you're standing on")
	check(not t.has("windline_ridge") and not t.has("clockspire"), "not places you haven't been to")
	check(RIFT.blocked_reason(s, "route1", "windline_ridge").contains("Not visited"), "an unvisited place says so")
	check(RIFT.blocked_reason(s, "route1", "clockspire") != "", "a locked place can't be reached")
	check(RIFT.can_go(s, "center", "hopewell_town"), "from a room in town, the Rift takes you out into that town")
	check(RIFT.leave_block("pagoda_floor_2") != "" and not RIFT.can_go(s, "pagoda_floor_2", "hopewell_town"), "no Rift out of the middle of the Pagoda climb")
	check(not RIFT.can_go(s, "the_margin", "hopewell_town"), "no Rift out of the Creator's Margin")
	# only places you have been to: every target is a visited place, whatever the save holds
	for map_id in ["route1", "center", "kogane_inn", "skystep_haven"]:
		for id in RIFT.targets(s, map_id):
			check(Journal.visited(s).has(id), "%s is only offered because you've been there" % id)
	var only_home := {"flags": {"intro_done": true, RIFT.UNLOCK_FLAG: true}, "visited": ["bedroom"], "map": "bedroom"}
	var home_targets := RIFT.targets(only_home, "bedroom")
	check(home_targets.size() == 1 and home_targets[0] == "hopewell_town", "a save that has only seen Hopewell can only go to Hopewell: %s" % str(RIFT.targets(only_home, "bedroom")))
	var old_save := {"flags": {"intro_done": true, RIFT.UNLOCK_FLAG: true, "spider_man_trusted": true}, "map": "hopewell_town"}
	var old_targets := RIFT.targets(old_save, "hopewell_town")
	check(old_targets.has("kogane_crossing") and not old_targets.has("windline_ridge") and not old_targets.has("sable_ink_cave"), "an old save without a visit list counts only the places its story flags prove: %s" % str(old_targets))
	# every place on the Town Map has a landing spot: a real spawn on its own map, on open ground, not on a door
	for p: Dictionary in Journal.places():
		var id := str(p.get("id", ""))
		var land := RIFT.landing(id)
		check(not land.is_empty(), "%s has a Rift landing spot (rift_spawn %s)" % [id, str(p.get("rift_spawn", ""))])
		if land.is_empty():
			continue
		var m := TownMap.load_file("res://data/maps/%s.json" % id)
		var cell := Vector2i(int(land["x"]), int(land["y"]))
		check(str(land["map"]) == id and not m.is_blocked(cell), "%s: landing %s is open ground" % [id, str(cell)])
		check(m.warp_at(cell).is_empty(), "%s: landing %s is not a door or exit" % [id, str(cell)])
		check(TownMap.DIRS.has(str(land["facing"])), "%s: landing faces a real direction" % id)
	# apply moves the save, and refuses (changing nothing) when it can't go
	var before := s.duplicate(true)
	check(not RIFT.apply(s, "route1", "windline_ridge") and s == before, "a refused trip leaves the save alone")
	check(RIFT.apply(s, "route1", "kogane_crossing"), "the trip goes")
	var land := RIFT.landing("kogane_crossing")
	check(str(s["map"]) == "kogane_crossing" and int(s["pos"][0]) == int(land["x"]) and int(s["pos"][1]) == int(land["y"]), "the save lands on Kogane's Rift spot")
	check(Story.has(s, RIFT.USED_FLAG), "the first trip is remembered")


func _run() -> void:
	rules()
	main = load("res://scenes/boot/main.tscn").instantiate()
	var path := "user://rift_travel_%d.json" % OS.get_process_id()
	main.set("save_path", path)
	main.set("wild_spawns", false)
	root.add_child(main)
	(main.get("settings") as Dictionary)["text_speed"] = "instant"
	await frames(3)
	main.call("begin_story", "Ava")
	var story: Dictionary = main.get("progress")["story"]
	Story.set_flag(story, "start_thought")
	Story.set_flag(story, "intro_done")
	Story.give_starter(story, "iron_man")
	Story.set_flag(story, "first_win")
	main.call("save_now")
	var w := await wait_overworld()
	if w == null:
		_finish(path)
		return
	# --- before the Rift Warden: the map has no RIFT TRAVEL and Z does nothing
	await tap(KEY_ESCAPE)
	check(w.menu != null, "Esc opens the menu")
	if w.menu == null:
		_finish(path)
		return
	w.menu.call("_open_world_map")
	await frames(2)
	var m: Control = child_of(w.menu, WORLD_MAP)
	check(m != null and not bool(m.get("rift_open")), "the Town Map has no Rift before the Rift Warden")
	if m != null:
		await tap(KEY_Z)
		check(main.get("current") == w and child_of(w.menu, WORLD_MAP) == m, "Z on the map doesn't travel yet")
		await tap(KEY_ESCAPE)
		await frames(2)
	await tap(KEY_ESCAPE)
	await frames(2)
	# --- after: travel to Kogane Crossing from the map
	Story.set_flag(story, RIFT.UNLOCK_FLAG)
	(story.get_or_add("visited", []) as Array).append_array(["route1", "route1_fork", "kogane_crossing"])
	w = await wait_overworld()
	if w == null:
		_finish(path)
		return
	var from_map := w.map.id
	await tap(KEY_ESCAPE)
	if w.menu == null:
		check(false, "Esc opens the menu again")
		_finish(path)
		return
	w.menu.call("_open_world_map")
	await frames(2)
	m = child_of(w.menu, WORLD_MAP)
	check(m != null and bool(m.get("rift_open")), "the Town Map shows the Rift once the Warden is beaten")
	if m == null:
		_finish(path)
		return
	m.set("selected", "windline_ridge")
	check(not bool(m.call("can_travel")), "an unvisited place can't be picked")
	await tap(KEY_Z)
	check(main.get("current") == w and str(story["map"]) == from_map, "Z on an unvisited place stays put")
	m.set("selected", "kogane_crossing")
	check(bool(m.call("can_travel")), "Kogane Crossing can be travelled to")
	await tap(KEY_Z)
	var k := await wait_overworld("kogane_crossing")
	check(k != null and k != w, "RIFT TRAVEL lands you in Kogane Crossing")
	if k != null:
		var land := RIFT.landing("kogane_crossing")
		check(k.player.cell == Vector2i(int(land["x"]), int(land["y"])), "on the Rift spot by the clinic")
		check(k.player.modulate.is_equal_approx(Color.WHITE), "you fade back in fully")
		check(k.menu == null and not k.busy, "the menu is gone and you can walk")
		check(str(story["map"]) == "kogane_crossing" and Story.has(story, RIFT.USED_FLAG), "the save knows where you are")
		# and back home again, straight from the map
		await tap(KEY_ESCAPE)
		if k.menu != null:
			k.menu.call("_open_world_map")
			await frames(2)
			var m2: Control = child_of(k.menu, WORLD_MAP)
			if m2 != null:
				m2.set("selected", "hopewell_town")
				await tap(KEY_Z)
				var h := await wait_overworld("hopewell_town")
				check(h != null, "and the Rift takes you back to Hopewell")
	_finish(path)


func _finish(path: String) -> void:
	print("RIFT TRAVEL: %d checks, %d failures" % [checks, failures])
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	main.queue_free()
	quit(1 if failures > 0 else 0)
