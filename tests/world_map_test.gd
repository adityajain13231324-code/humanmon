extends SceneTree
## The world map v2 (Chapter 4 plan): Region and Area views, the live marker, fog of war and the minimap.
## Godot --headless --path <project> --script res://tests/world_map_test.gd
## Set HUMANMON_MAP_SHOTS=<folder> and run with a window to save pictures of the screens.

const WORLD_MAP := preload("res://scripts/overworld/world_map_screen.gd")
var main: Control
var checks := 0
var failures := 0
var shots := OS.get_environment("HUMANMON_MAP_SHOTS")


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
	await frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))


func wait_overworld(map_id := "") -> OverworldScreen:
	await frames(3)
	for i in 300:
		var w := main.get("current") as OverworldScreen
		if w != null and (map_id == "" or w.map.id == map_id):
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


func rules() -> void:
	# --- places on the world canvas
	for p: Dictionary in Journal.places():
		var at := WORLD_MAP.world_pos(p)
		check(Rect2(Vector2.ZERO, WORLD_MAP.WORLD).grow(-20).has_point(at), "%s sits on the world canvas" % p["id"])
		var r := WORLD_MAP.world_rect(p)
		check(r.has_point(at) and Rect2(Vector2.ZERO, WORLD_MAP.WORLD).encloses(r), "%s's marker area holds its spot" % p["id"])
		if p.has("pos"):
			check(WORLD_MAP.PAINTED_AT.has_point(at), "%s is on the painted board" % p["id"])
		# every place is an outdoor map you can stand on, so the marker has a map size to work from
		var d := Journal._load(Journal.MAP_PATH % str(p["id"]))
		check(int(d.get("width", 0)) > 0 and int(d.get("height", 0)) > 0, "%s has a map for the live marker" % p["id"])
	# every outdoor map belongs to a place on the map
	var dir := DirAccess.open("res://data/maps")
	for f in dir.get_files():
		if not f.ends_with(".json") or f in ["door_frames.json", "map_glows.json"]:
			continue
		var d := Journal._load("res://data/maps/" + f)
		if d.has("width") and not bool(d.get("indoor", false)) and str(d.get("id", "")) != "the_margin":
			check(Journal.region_of(str(d["id"])) != "", "outdoor map %s belongs to a place" % d["id"])
	# --- fog of war
	var s := {"visited": ["hopewell_town", "route1"]}
	Fog.migrate(s)
	check(Fog.all_seen(s, "route1") and not Fog.all_seen(s, "north_rail"), "an old save keeps the maps it already visited uncovered")
	Fog.migrate(s)
	check(Fog.all_seen(s, "route1"), "migrating twice changes nothing")
	check(not Fog.seen(s, "north_rail", 36, 40, 0, 0), "a new map starts covered")
	check(Fog.reveal(s, "north_rail", 36, 40, Vector2i(10, 10)), "walking uncovers chunks")
	check(Fog.seen_cell(s, "north_rail", 36, 40, Vector2i(10, 10)) and Fog.seen_cell(s, "north_rail", 36, 40, Vector2i(14, 10)), "the chunks round you are uncovered")
	check(not Fog.seen_cell(s, "north_rail", 36, 40, Vector2i(30, 35)), "far chunks stay covered")
	check(not Fog.reveal(s, "north_rail", 36, 40, Vector2i(10, 10)), "standing still uncovers nothing new")
	var part := Fog.explored(s, "north_rail", 36, 40)
	check(part > 0.0 and part < 0.5, "explored share grows a little (%.2f)" % part)
	Fog.reveal(s, "north_rail", 36, 40, Vector2i(30, 35))
	check(Fog.explored(s, "north_rail", 36, 40) > part, "walking further explores more")
	# the save keeps it (Story.clean), and junk is dropped
	var db: ContentDB = main.get("content")
	var st := Story.new_story("Ava")
	st["fog"] = (s["fog"] as Dictionary).duplicate()
	st["fog"]["junk"] = 12
	st["last_outdoor"] = ["kogane_crossing", 20, 9]
	var clean := Story.clean(JSON.parse_string(JSON.stringify(st)), db)
	check(str(clean.get("fog", {}).get("north_rail", "")) == str(s["fog"]["north_rail"]), "fog survives save and load")
	check(not (clean.get("fog", {}) as Dictionary).has("junk"), "broken fog entries are dropped")
	check(clean.get("last_outdoor", []) == ["kogane_crossing", 20, 9], "the last outdoor tile survives save and load")
	Fog._cache.clear()
	check(Fog.seen_cell(clean, "north_rail", 36, 40, Vector2i(10, 10)), "loaded fog reads back the same")


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		root.unfocusable = true
	main = load("res://scenes/boot/main.tscn").instantiate()
	var path := "user://world_map_test_%d.json" % OS.get_process_id()
	main.set("save_path", path)
	main.set("wild_spawns", false)
	root.add_child(main)
	(main.get("settings") as Dictionary)["text_speed"] = "instant"
	await frames(3)
	rules()
	# --- the real screens, on Route 1 with a partner
	main.call("begin_story", "Ava")
	var story: Dictionary = main.get("progress")["story"]
	for f in ["start_thought", "intro_done", "met_mom"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "iron_man")
	Story.set_flag(story, "first_win")
	story["map"] = "route1"
	story["pos"] = [12, 30]
	main.call("save_now")
	main.call("show_overworld")
	var w := await wait_overworld("route1")
	if w == null:
		_finish(path)
		return
	check(Fog.seen_cell(story, "route1", w.map.width, w.map.height, w.player.cell), "arriving uncovers the ground round you")
	check(w.minimap != null and w.minimap.wanted(), "the minimap shows outdoors once you have a partner")
	await frames(30)
	await capture("field_minimap")
	await tap(KEY_N)
	check(not bool((main.get("settings") as Dictionary).get("minimap", true)) and not w.minimap.wanted(), "N hides the minimap")
	await tap(KEY_N)
	check(w.minimap.wanted(), "N brings it back")
	# --- Region view
	await tap(KEY_M)
	var m: Control = child_of(w, WORLD_MAP)
	check(m != null and str(m.get("view")) == "region", "M opens the world map on the Region view")
	if m == null:
		_finish(path)
		return
	var at: Vector2 = m.call("marker_world")
	var rect: Rect2 = WORLD_MAP.world_rect(Journal.place("route1"))
	check(rect.has_point(at), "your marker sits inside Route 1's area")
	var c0 := w.player.cell
	var corner_a := Vector2(rect.position.x + ((c0.x + 0.5) / w.map.width) * rect.size.x, rect.position.y + ((c0.y + 0.5) / w.map.height) * rect.size.y)
	check(at.distance_to(corner_a) < 0.01, "the marker matches your tile on Route 1")
	await capture("region_view")
	await tap(KEY_MINUS)
	check(is_equal_approx(float(m.call("zoom")), WORLD_MAP.ZOOMS[0]), "- zooms out to the whole world")
	await capture("region_zoomed_out")
	await tap(KEY_EQUAL)
	await tap(KEY_EQUAL)
	check(is_equal_approx(float(m.call("zoom")), WORLD_MAP.ZOOMS[2]), "+ zooms in close")
	await capture("region_zoomed_in")
	await tap(KEY_MINUS)
	# --- Area view
	await tap(KEY_TAB)
	check(str(m.get("view")) == "area", "Tab switches to the Area view")
	await capture("area_view")
	await tap(KEY_EQUAL)
	await capture("area_view_close")
	await tap(KEY_E)
	check(str(m.get("view")) == "region", "E switches back")
	await tap(KEY_ESCAPE)
	await frames(3)
	check(child_of(w, WORLD_MAP) == null and not w.busy, "Esc closes the map")
	# --- walking moves the marker; the fog follows you
	var before := Fog.explored(story, "route1", w.map.width, w.map.height)
	w.player.place(Vector2i(20, 10))
	story["pos"] = [20, 10]
	Fog.reveal(story, "route1", w.map.width, w.map.height, Vector2i(20, 10))
	check(Fog.explored(story, "route1", w.map.width, w.map.height) > before, "a new spot uncovers more of the map")
	await tap(KEY_M)
	m = child_of(w, WORLD_MAP)
	if m != null:
		var moved: Vector2 = m.call("marker_world")
		check(moved.distance_to(at) > 1.0 and rect.has_point(moved), "the marker moved with you")
		await tap(KEY_ESCAPE)
	_finish(path)


func _finish(path: String) -> void:
	print("WORLD MAP: %d checks, %d failures" % [checks, failures])
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	main.queue_free()
	quit(1 if failures > 0 else 0)
