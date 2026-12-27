extends SceneTree
## Chapter 4, first stretch, on the real screens: the gap behind the Ink Warden's pool in Sable Ink Cave (rubble
## until Jun's hook, a STEP gap, the hooded writer's sketch), the Mire Path (Reed Camp, Moss, the swinging Lantern
## Gate and STILL, the Fog Bank with gold posts and blue wisps, trainers, wild heroes, STEP gaps, the shut west gate)
## and the Journal moving from Chapter 3 into Chapter 4.
## godot --headless --fixed-fps 120 --path . -s tests/chapter4_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://chapter4_test_%d.json" % Time.get_ticks_usec()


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


## Every cell you can reach from `from`, treating STEP gaps and STILL things as crossable (you have both powers).
func reachable(m: TownMap, from: Vector2i, extra: Dictionary) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d: Vector2i in TownMap.DIRS.values():
			var n: Vector2i = c + d
			if seen.has(n) or not m.in_bounds(n):
				continue
			if m.is_blocked(n) and not extra.has(n):
				continue
			seen[n] = true
			queue.append(n)
	return seen


func data_test() -> void:
	var text := StoryText.load_file()
	check(text.errors.is_empty(), "the dialogue files load (%s)" % str(text.errors))
	for id in ["mire_path", "sable_ink_cave"]:
		check(Story.MAPS.has(id) and Story.LARGE_ROUTE_MAPS.has(id), "%s is a Story map" % id)
		var m := TownMap.load_file(PATH % id)
		check(m.errors.is_empty() and text.check_map(m).is_empty(), "%s loads and everyone on it has lines (%s)" % [id, str(m.errors + text.check_map(m))])
	var mire := TownMap.load_file(PATH % "mire_path")
	# every walkable cell can be reached from the Drowned Stair once you can STEP and STILL
	var start := Vector2i(24, 1)
	var reach := reachable(mire, start, {})
	var lonely := 0
	for y in mire.height:
		for x in mire.width:
			if not mire.is_blocked(Vector2i(x, y)) and not reach.has(Vector2i(x, y)):
				lonely += 1
	check(lonely == 0, "every walkable cell of the Mire Path joins up (%d cut off)" % lonely)
	for n: Dictionary in mire.npcs:
		var c := Vector2i(int(n["x"]), int(n["y"]))
		check(not mire.is_blocked(c), "%s stands on a walkable cell" % n["id"])
	for p: Dictionary in mire.pickups:
		check(reach.has(Vector2i(int(p["x"]), int(p["y"]))), "pickup %s can be reached" % p["id"])
	for s: Dictionary in mire.signs:
		for c: Array in s["cells"]:
			check(mire.is_blocked(Vector2i(int(c[0]), int(c[1]))), "sign %s stands on a blocked cell" % s["id"])
			check(text.section("signs").has(str(s["id"])), "sign %s has words" % s["id"])
	# the Lantern Gate: one thing, two cells across both lanes of the boardwalk
	check(mire.still_things.size() == 1 and (mire.still_things[0]["cells"] as Array).size() == 2, "the Mire Path has one STILL thing: the Lantern Gate")
	check(ResourceLoader.exists(str(mire.still_things[0]["texture"])), "the Lantern Gate's picture is in")
	# without STILL the gate cuts the map in two: the south half can't be reached from the stair
	var gate_cells := {}
	for c: Array in mire.still_things[0]["cells"]:
		gate_cells[Vector2i(int(c[0]), int(c[1]))] = true
		mire.set_blocked(Vector2i(int(c[0]), int(c[1])), true)
	check(not reachable(mire, start, {}).has(Vector2i(24, 22)), "without STILL the gate blocks the boardwalk south")
	check(reachable(mire, start, gate_cells).has(Vector2i(24, 22)), "with STILL you can walk south past it")
	# STEP gaps: both have somewhere to land on each side
	check(mire.step_gaps.size() == 2, "the Mire Path has two STEP gaps (the Sunken Log and the shard islet)")
	# the fog: a rect inside the map, posts on water (not walkable), wisps over the fake way
	var fog: Dictionary = mire.fog
	var r: Array = fog.get("rect", [])
	check(r.size() == 4 and int(r[0]) >= 0 and int(r[1]) >= 0 and int(r[0]) + int(r[2]) <= mire.width and int(r[1]) + int(r[3]) <= mire.height, "the fog sits inside the map")
	for c: Array in fog.get("posts", []):
		check(mire.is_blocked(Vector2i(int(c[0]), int(c[1]))), "gold post %s stands beside the walk, not on it" % str(c))
	check((fog.get("posts", []) as Array).size() >= 6 and (fog.get("wisps", []) as Array).size() >= 3, "gold posts and blue wisps are placed")
	check(is_equal_approx(MireFog.thickness(0.0, 40.0), 0.0) and is_equal_approx(MireFog.thickness(10.0, 40.0), 1.0)
		and is_equal_approx(MireFog.thickness(30.0, 40.0), 0.0) and MireFog.thickness(2.0, 40.0) > 0.0, "the fog rolls in, stays, rolls out and stays out")
	# wild heroes: the Mire Path's grass
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	var area: Dictionary = wild["areas"].get("mire_path", {})
	check(str(area.get("map", "")) == "mire_path", "the Mire Path has wild heroes")
	var grass := 0
	for patch: Array in area.get("patches", []):
		for x in range(int(patch[0]), int(patch[0]) + int(patch[2])):
			for y in range(int(patch[1]), int(patch[1]) + int(patch[3])):
				if mire.is_tall_grass(Vector2i(x, y)):
					grass += 1
	check(grass >= 40, "its grass patches are tall grass on the map (%d cells)" % grass)
	# trainers and the Blot ambush have encounters, with heroes that exist
	var enc: Dictionary = {}
	for e: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string("res://data/encounters/encounters.json")) as Dictionary)["encounters"]:
		enc[str(e["id"])] = e
	for id in ["mire_tam", "mire_ottilie", "mire_wisp_blot"]:
		check(enc.has(id), "encounter %s exists" % id)
	# the cave: the gap behind the pool
	var cave := TownMap.load_file(PATH % "sable_ink_cave")
	check(cave.step_gaps.size() == 1 and not cave.warp_at(Vector2i(7, 2)).is_empty() and str(cave.warp_at(Vector2i(7, 2))["to"]) == "mire_path", "Sable Ink Cave has the gap and the way down")
	check(cave.spawns.has("from_mire") and mire.spawns.has("from_cave"), "the cave and the Mire Path have spawns for each other")
	# the world map knows the Mire Path, joined to the cave
	var place := Journal.place("mire_path")
	check(not place.is_empty() and Journal.region_of("mire_path") == "mire_path", "the Mire Path is a place on the world map")
	check((Journal.place("sable_ink_cave").get("links", []) as Array).has("mire_path"), "a road joins the cave to the Mire Path")


const LW_ROOMS := ["lanternwick_hall", "lanternwick_inn", "lanternwick_sedge", "lanternwick_clinic", "lanternwick_mart",
	"lanternwick_juniper", "lanternwick_ferry"]


func town_data_test() -> void:
	var text := StoryText.load_file()
	var lw := TownMap.load_file(PATH % "lanternwick")
	check(Story.MAPS.has("lanternwick") and lw.errors.is_empty() and text.check_map(lw).is_empty(), "Lanternwick loads and everyone in it has lines (%s)" % str(lw.errors + text.check_map(lw)))
	var start := Vector2i(int(lw.spawn("from_mire")[0]), int(lw.spawn("from_mire")[1]))
	var reach := reachable(lw, start, {})
	var lonely := 0
	for y in lw.height:
		for x in lw.width:
			if not lw.is_blocked(Vector2i(x, y)) and not reach.has(Vector2i(x, y)):
				lonely += 1
	check(lonely == 0, "every walkable cell of Lanternwick joins up (%d cut off)" % lonely)
	for n: Dictionary in lw.npcs:
		check(not lw.is_blocked(Vector2i(int(n["x"]), int(n["y"]))), "%s stands on a walkable cell" % n["id"])
	for s: Dictionary in lw.signs:
		check(text.section("signs").has(str(s["id"])), "sign %s has words" % s["id"])
	# every door opens a room, and every room leads back out to the cell below its door
	var doors := 0
	for wp: Dictionary in lw.warps:
		if str(wp.get("kind", "")) != "door":
			continue
		doors += 1
		var room_id := str(wp["to"])
		check(LW_ROOMS.has(room_id) and Story.MAPS.has(room_id), "door to %s is a Story map" % room_id)
		var room := TownMap.load_file(PATH % room_id)
		check(room.errors.is_empty() and text.check_map(room).is_empty() and room.indoor, "%s loads and everyone in it has lines (%s)" % [room_id, str(room.errors + text.check_map(room))])
		var back: Dictionary = room.warp_at(Vector2i(7, 11))
		check(str(back.get("to", "")) == "lanternwick" and lw.spawns.has(str(back.get("spawn", ""))), "%s leads back out into town" % room_id)
		var out: Array = lw.spawn(str(back.get("spawn", "entrance")))
		check(Vector2i(int(out[0]), int(out[1])) == Vector2i(int(wp["x"]), int(wp["y"]) + 1), "%s puts you back in front of its door" % room_id)
	check(doors == LW_ROOMS.size(), "Lanternwick has %d doors into rooms (%d)" % [LW_ROOMS.size(), doors])
	# the Lantern Tree: one light per Stone, shown once that Stone is awake
	var lights := 0
	for o: Dictionary in lw.overlays:
		if str(o.get("texture", "")).contains("tree_light_") and str(o.get("show_if", "")) != LanternScenes.FESTIVAL_FLAG:
			lights += 1
			check(str(o.get("show_if", "")).begins_with("stone_awake_") and ResourceLoader.exists(str(o["texture"])), "tree light %s shows with its Stone" % o["texture"])
	check(lights == 6, "the Lantern Tree has six lanterns")
	# the shop and the healers
	var shops: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/shops.json"))
	check((shops.get("shops", shops) as Dictionary).has("lanternwick"), "the Mart Boat has stock")
	check(str(text.pick_talk("lw_fenna", {}).get("event", "")) == "nurse_heal", "Nurse Fenna heals")
	check(str(text.pick_talk("lw_rue", {}).get("event", "")) == "inn_rest", "you can rest at the Wick Inn")
	check(text.pick_talk("lw_oona", {"lw_arrival_seen": true}).get("set", []).has("lw_lights_quest"), "Granny Oona asks for the lost lights")
	# the Mire Path's south end leads into town and back
	var mire := TownMap.load_file(PATH % "mire_path")
	check(str(mire.warp_at(Vector2i(24, mire.height - 1)).get("to", "")) == "lanternwick" and str(lw.warp_at(Vector2i(0, 12)).get("to", "")) == "mire_path", "the Mire Path and Lanternwick's west gate join")
	check(Journal.region_of("lanternwick_inn") == "lanternwick" and not Journal.place("lanternwick").is_empty(), "Lanternwick and its rooms are on the world map")


func lagoon_data_test() -> void:
	var text := StoryText.load_file()
	var lg := TownMap.load_file(PATH % "lantern_lagoon")
	check(Story.MAPS.has("lantern_lagoon") and lg.errors.is_empty() and text.check_map(lg).is_empty(), "the Lantern Lagoon loads and everyone on it has lines (%s)" % str(lg.errors + text.check_map(lg)))
	var start := Vector2i(int(lg.spawn("from_ferry")[0]), int(lg.spawn("from_ferry")[1]))
	var reach := reachable(lg, start, {})
	var lonely := 0
	for y in lg.height:
		for x in lg.width:
			if not lg.is_blocked(Vector2i(x, y)) and not reach.has(Vector2i(x, y)):
				lonely += 1
	check(lonely == 0, "every walkable cell of the lagoon joins up (%d cut off)" % lonely)
	for n: Dictionary in lg.npcs:
		check(not lg.is_blocked(Vector2i(int(n["x"]), int(n["y"]))), "%s stands on a walkable cell" % n["id"])
	# each light needs its own trick: walk, STEP, STILL
	var still_cells := {}
	for c: Array in lg.still_things[0]["cells"]:
		still_cells[Vector2i(int(c[0]), int(c[1]))] = true
	var gap_cells := {}
	for c: Array in lg.step_gaps[0]["cells"]:
		gap_cells[Vector2i(int(c[0]), int(c[1]))] = true
	for c in still_cells:
		lg.set_blocked(c, true)
	for c in gap_cells:
		lg.set_blocked(c, true)
	var walk_only := reachable(lg, start, {})
	check(walk_only.has(Vector2i(5, 19)), "the west light can be walked to")
	check(not walk_only.has(Vector2i(30, 17)) and reachable(lg, start, gap_cells).has(Vector2i(30, 17)), "the east light needs STEP")
	check(not walk_only.has(Vector2i(4, 5)) and reachable(lg, start, still_cells).has(Vector2i(4, 5)), "the north-west light needs STILL")
	check(str(text.pick_talk("lw_marisol", {"lw_lights_quest": true}).get("event", "")) == "ferry", "Marisol rows you out once Oona asks")
	check(str(text.pick_talk("lagoon_marisol", {}).get("to", "")) == "lanternwick", "and rows you back")
	var lw := TownMap.load_file(PATH % "lanternwick")
	check(lw.spawns.has("from_lagoon"), "Lanternwick has a spot on the pier for the ferry")
	check(text.pick_talk("lw_oona", {"lw_lights_found": true}).get("set", []).has("lw_lights_returned"), "Oona takes the lights home")
	var enc: Dictionary = {}
	for e: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string("res://data/encounters/encounters.json")) as Dictionary)["encounters"]:
		enc[str(e["id"])] = e
	check(enc.has("lagoon_jun") and (enc["lagoon_jun"]["enemies"] as Array).size() == 4, "Jun's fourth battle has four heroes")


func journal_test() -> void:
	var s := Story.new_story("J4")
	# everything before Chapter 3's last step is done
	for ch: Dictionary in Journal.data()["chapters"]:
		if str(ch["id"]) == "chapter4":
			break   # Chapter 4 and everything after it are still to come
		for step: Dictionary in ch["steps"]:
			if str(ch["id"]) == "chapter3" and str(step["id"]) == "next":
				continue
			for cond in step.get("done", []):
				var c := str(cond).split("|")[0]
				if c.begins_with("visited:"):
					Story.note_visit(s, c.trim_prefix("visited:"))
				elif c.begins_with("awake:"):
					for st in ["reality", "space", "time"]:
						Story.awaken_stone(s, st)
				elif not c.begins_with("!"):
					Story.set_flag(s, c)
	var next := Journal.next_step(s)
	check(Journal.chapter(s).get("id") == "chapter3" and next.get("id") == "next" and str(next.get("where")) == "sable_ink_cave", "after Jun's hook the Journal points at the cave gap")
	var mk: Variant = next.get("marker")
	check(typeof(mk) == TYPE_DICTIONARY and str(mk["map"]) == "sable_ink_cave", "the gold star marks the gap in the cave")
	Story.note_visit(s, "mire_path")
	check(Journal.chapter(s).get("id") == "chapter4" and Journal.next_step(s).get("id") == "reed_camp", "reaching the Mire Path starts Chapter 4 at Reed Camp")
	Story.set_flag(s, "mire_moss_met")
	check(Journal.next_step(s).get("id") == "lantern_gate", "after Moss, the Lantern Gate")
	Story.set_flag(s, "used_still")
	check(Journal.next_step(s).get("id") == "fog_bank", "past the gate, follow gold to Lanternwick")
	Story.note_visit(s, "lanternwick")
	check(Journal.next_step(s).get("id") == "oona", "in Lanternwick, Granny Oona")
	Story.set_flag(s, "lw_lights_quest")
	check(Journal.next_step(s).get("id") == "ferry", "after Oona, Marisol's ferry")
	Story.note_visit(s, "lantern_lagoon")
	check(Journal.next_step(s).get("id") == "lights", "on the lagoon, find the three lights")
	for f in LanternScenes.LIGHTS:
		Story.set_flag(s, f)
	LanternScenes.after_flags(s)
	check(Story.has(s, "lw_lights_found") and Journal.next_step(s).get("id") == "jun_memory", "all three lights found: Jun's memory")
	Story.set_flag(s, "lw_jun_memory")
	check(Journal.next_step(s).get("id") == "lights_home", "then take the lights home")
	Story.set_flag(s, "lw_lights_returned")
	check(Journal.next_step(s).get("id") == "grove", "then south into the Mirror Grove")
	Story.note_visit(s, "mirror_grove_maze")
	check(Journal.next_step(s).get("id") == "maze", "then find a way through the Fog Maze ")
	Story.set_flag(s, "mh_entered")
	check(Journal.next_step(s).get("id") == "hall", "then through the Mirror Hall")
	Story.set_flag(s, "mh_plate_3")
	check(Journal.next_step(s).get("id") == "pool", "then the Lantern Warden")
	Story.set_flag(s, "lantern_warden_defeated")
	check(Journal.next_step(s).get("id") == "relight", "then home to Lanternwick")
	Story.set_flag(s, "lw_relit")
	check(Journal.next_step(s).get("id") == "upriver", "then on into Chapter 5: Marisol rows you up the river (%s)" % str(Journal.next_step(s).get("id")))


func cave_test() -> void:
	var w := await setup("sable_ink_cave", "entrance")
	check(w != null, "Sable Ink Cave opens")
	if w == null:
		return
	check(w.map.is_blocked(Vector2i(7, 5)), "rubble closes the cave's north pocket before Jun's hook")
	Story.set_flag(story, "cs_jun_left")
	w.call("_refresh_overlays")
	check(not w.map.is_blocked(Vector2i(7, 5)), "after Jun's hook the rubble is gone")
	var said := await face_and_use(w, Vector2i(7, 5), "left")
	check(said.contains("six circles"), "the hooded writer's sketch is on the wall (%s)" % said)
	await face_and_use(w, Vector2i(7, 5), "up")
	check(w.player.cell == Vector2i(7, 3), "STEP takes you over the gap")
	w.player.place(Vector2i(7, 3))
	w.set("_blocked_direction", "")
	w.call("_try_step", "up")
	if w.player.frame_walk:
		w.call("_advance_player", 24)
	await drive(w, 0)
	var m := await ready_at("mire_path")
	check(m != null and m.player.cell == Vector2i(24, 1), "walking up the passage takes you down the Drowned Stair to the Mire Path")


func mire_test() -> void:
	var w := await setup("mire_path", "from_cave")
	check(w != null, "the Mire Path opens")
	if w == null:
		return
	check(w.get("_fog") != null and w.get("_still") != null, "the fog and the Lantern Gate are on the map")
	# Moss heals and gives the rule
	var said := await face_and_use(w, Vector2i(25, 8), "up")
	check(said.contains("follow gold") and Story.has(story, "mire_moss_met"), "Moss heals you and says: follow gold, never blue")
	# the gate: moving, it blocks both lanes
	var still: StillThings = w.get("_still")
	var gate := Vector2i(24, 13)
	check(w.map.is_blocked(gate) and w.map.is_blocked(Vector2i(25, 13)), "the swinging lantern blocks both lanes")
	Story.set_flag(story, "stone_awake_time", false)
	said = await face_and_use(w, Vector2i(24, 12), "down")
	check(said.contains("never stops moving") and w.map.is_blocked(gate), "without the Time Stone it just keeps swinging")
	Story.awaken_stone(story, "time")
	said = await face_and_use(w, Vector2i(24, 12), "down")
	check(said.contains("STILL") and still.is_frozen("mire_lantern_gate") and not w.map.is_blocked(gate), "STILL holds the lantern and the boardwalk is free")
	check(Story.has(story, "used_still") and Story.has(story, StillThings.FLAG_LEARNED), "using STILL is remembered")
	# standing on it when time runs out: it waits for you
	w.player.place(gate)
	still.tick(10.0)
	check(still.is_frozen("mire_lantern_gate") and not w.map.is_blocked(gate), "it never starts again while you stand under it")
	w.player.place(Vector2i(24, 15))
	if w.partner != null:
		w.partner.call("_restart")
	still.tick(0.1)
	check(not still.is_frozen("mire_lantern_gate") and w.map.is_blocked(gate), "once you're off it, it swings again")
	# fog over the Fog Bank
	var fog: MireFog = w.get("_fog")
	fog.t = 9.0
	fog.tick(0.0)
	check(fog.amount > 0.9 and fog.hides(Vector2i(37, 24), Vector2i(24, 24), 32) and not fog.hides(Vector2i(26, 24), Vector2i(24, 24), 32), "thick fog hides the far boardwalk, not the near one")
	check(not fog.hides(Vector2i(24, 5), Vector2i(24, 24), 32), "fog stays in the Fog Bank")
	# through the west gate into Lanternwick: the town at dusk, and Oona
	w.player.place(Vector2i(24, 38))
	w.set("_blocked_direction", "")
	w.call("_try_step", "down")
	if w.player.frame_walk:
		w.call("_advance_player", 24)
	await drive(w, 0)
	var town := await ready_at("lanternwick")
	check(town != null and Story.has(story, "lw_arrival_seen"), "walking through the west gate brings you to Lanternwick at dusk")
	if town == null:
		return
	check(town.player.cell == Vector2i(1, 12), "you arrive at the west gate")
	check(town.map.is_blocked(Vector2i(22, 32)), "the fog wall closes the south boardwalk")
	var said2 := await face_and_use(town, Vector2i(9, 7), "down")
	check(said2.contains("lagoon") and Story.has(story, "lw_lights_quest"), "Oona asks you to bring back the lost lights")
	# into the clinic boat and back out
	await face_and_use(town, Vector2i(6, 12), "up")
	var clinic := await ready_at("lanternwick_clinic")
	check(clinic != null, "the clinic boat's door opens")


func lagoon_live_test() -> void:
	var w := await setup("lanternwick", "from_lagoon")
	check(w != null, "Lanternwick's pier opens")
	if w == null:
		return
	Story.set_flag(story, "lw_lights_quest")
	await face_and_use(w, Vector2i(42, 24), "right", 0)
	var lg := await ready_at("lantern_lagoon")
	check(lg != null and Story.has(story, "rode_ferry"), "Marisol rows you out to the Lantern Lagoon")
	if lg == null:
		return
	check(lg.player.cell == Vector2i(17, 25), "you step off at the lagoon dock")
	var said := await face_and_use(lg, Vector2i(18, 20), "up")
	check(said.contains("still here") and Story.has(story, "flick_met"), "Flick: I'm still here. I think.")
	await face_and_use(lg, Vector2i(6, 19), "left")
	check(Story.has(story, "lw_lost_light_1") and not lg.npcs.has("lw_lost_light_1"), "you pick up the first lost light")
	# STILL the lily whirlpool and walk over it
	var still: StillThings = lg.get("_still")
	check(still != null and lg.map.is_blocked(Vector2i(9, 8)), "the lily raft spins, so you can't step on it")
	await face_and_use(lg, Vector2i(10, 8), "left")
	check(still.is_frozen("lagoon_whirl") and not lg.map.is_blocked(Vector2i(9, 8)), "STILL holds the lily raft")
	# Jun waits until you have all three lights
	said = await face_and_use(lg, Vector2i(17, 4), "up")
	check(said.contains("Find your lights") and main.get("current") == lg, "Jun won't battle before you have your lights")


## Steps between two cells (walls only), or -1.
func steps_between(m: TownMap, a: Vector2i, b: Vector2i) -> int:
	var dist := {a: 0}
	var queue: Array[Vector2i] = [a]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == b:
			return int(dist[c])
		for d: Vector2i in TownMap.DIRS.values():
			var n: Vector2i = c + d
			if dist.has(n) or not m.in_bounds(n) or m.is_blocked(n):
				continue
			dist[n] = int(dist[c]) + 1
			queue.append(n)
	return -1


func maze_data_test() -> void:
	var m := TownMap.load_file(PATH % "mirror_grove_maze")
	check(m.errors.is_empty(), "the Fog Maze loads")
	if not m.errors.is_empty():
		return
	check(StoryText.load_file("res://data/story/chapter4_dialogue.json").check_map(m).is_empty(), "everyone in the Fog Maze has words")
	var lw := TownMap.load_file(PATH % "lanternwick")
	var down := lw.warp_at(Vector2i(22, lw.height - 1))
	check(str(down.get("to", "")) == "mirror_grove_maze" and lw.spawns.has("from_grove"), "Lanternwick's south boardwalk leads into the Mirror Grove and back")
	var start := Vector2i(16, 28)
	var through := steps_between(m, start, Vector2i(16, 2))
	check(through > 40, "the maze is a real maze: %d steps from the way in to the way out" % through)
	var oil: Dictionary = m.oil
	var max_oil := int(oil.get("max", 0))
	var stands: Array[Vector2i] = [start]
	for l: Dictionary in oil.get("lamps", []):
		var c := Vector2i(int(l["x"]), int(l["y"]))
		var st := Vector2i(int(l["stand"][0]), int(l["stand"][1]))
		check(m.is_blocked(c) and not m.is_blocked(st) and c - st in TownMap.DIRS.values(), str(l["id"]) + " stands beside the path, facing you")
		check(steps_between(m, start, st) >= 0, str(l["id"]) + " can be reached")
		stands.append(st)
	stands.append(Vector2i(16, 2))
	var worst := 0
	for i in range(stands.size() - 1):
		worst = maxi(worst, steps_between(m, stands[i], stands[i + 1]))
	check(stands.size() >= 6 and worst > 0 and worst <= max_oil - 15, "lanterns come often enough that a full lamp always reaches the next one (worst gap %d steps, lamp %d)" % [worst, max_oil])
	check((JSON.parse_string(FileAccess.get_file_as_string("res://data/encounters/encounters.json")) as Dictionary).get("encounters", []).any(
			func(x: Dictionary) -> bool: return x.get("id") == "mg_ivo"), "Fog Hermit Ivo has a team")


## Can you and your Reflection stand on `plate` together, starting in the gateway at the bottom of rows top..bottom?
## Walls on the Reflection's side hold it back; with `still`, you may also walk alone (STILL holds it).
func plate_reachable(m: TownMap, plate: Dictionary, top: int, bottom: int, still: bool) -> bool:
	var sum := int(m.mirror.get("sum_x", 29))
	var you0 := Vector2i(6, bottom)
	var start := [you0, Vector2i(sum - you0.x, you0.y)]
	var goal := [Vector2i(int(plate["you"][0]), int(plate["you"][1])), Vector2i(int(plate["twin"][0]), int(plate["twin"][1]))]
	var seen := {start: true}
	var queue: Array = [start]
	var free := func(c: Vector2i, west: bool) -> bool:
		return c.y >= top and c.y <= bottom and not m.is_blocked(c) and ((c.x < 14) if west else (c.x > 15))
	while not queue.is_empty():
		var st: Array = queue.pop_front()
		if st == goal:
			return true
		for d: String in TownMap.DIRS:
			var p: Vector2i = st[0] + TownMap.DIRS[d]
			if not free.call(p, true):
				continue
			var t: Vector2i = st[1] + TownMap.DIRS[MirrorTwin.mirror_dir(d)]
			var nexts := [[p, t if free.call(t, false) else st[1]]]
			if still:
				nexts.append([p, st[1]])
			for n: Array in nexts:
				if not seen.has(n):
					seen[n] = true
					queue.append(n)
	return false


func hall_data_test() -> void:
	var m := TownMap.load_file(PATH % "mirror_grove_hall")
	check(m.errors.is_empty(), "the Mirror Hall loads")
	if not m.errors.is_empty():
		return
	check(StoryText.load_file("res://data/story/chapter4_dialogue.json").check_map(m).is_empty(), "everyone and every sign in the Mirror Hall has words")
	var plates: Array = m.mirror.get("plates", [])
	check(plates.size() == 3, "three rooms, three pairs of plates")
	if plates.size() != 3:
		return
	var bands := [[15, 20], [8, 13], [1, 6]]
	check(plate_reachable(m, plates[0], 15, 20, false), "room 1: just stand on your plate, your Reflection stands on its")
	check(plate_reachable(m, plates[1], 8, 13, false), "room 2: a pillar on its side holds your Reflection back, so you can get out of step")
	check(not plate_reachable(m, plates[2], 1, 6, false), "room 3: no wall helps, you can't do it by walking")
	check(plate_reachable(m, plates[2], 1, 6, true), "room 3: with STILL you can")
	for b in bands:
		check(not m.is_blocked(Vector2i(6, b[0] - 1)) and not m.is_blocked(Vector2i(23, b[0] - 1)) or b[0] == 1, "rows %d to %d: a gateway north on both sides" % b)
	var maze := TownMap.load_file(PATH % "mirror_grove_maze")
	check(str(maze.warp_at(Vector2i(16, 1)).get("to", "")) == "mirror_grove_hall" and m.spawns.has("entrance"), "the Fog Maze's stairs lead down to the Mirror Hall")


func hall_live_test() -> void:
	var h := await setup("mirror_grove_hall", "entrance")
	check(h != null, "the Mirror Hall opens")
	if h == null:
		return
	var tw: MirrorTwin = h.get("_twin")
	check(tw != null and tw.actor.cell == Vector2i(23, 20), "your Reflection stands across the glass from you")
	check(h.map.is_blocked(Vector2i(6, 14)) and h.map.is_blocked(Vector2i(23, 14)), "the glass gates north are shut")
	tw.follow("left", 16)
	for _i in 60:
		await process_frame
	check(tw.actor.cell == Vector2i(24, 20), "you step left, it steps right")
	tw.match_you(Vector2i(4, 18))
	h.player.place(Vector2i(4, 17))
	tw.actor.place(Vector2i(25, 17))
	var p := tw.arrived(h.player.cell)
	check(str(p.get("flag", "")) == "mh_plate_1" and Story.has(story, "mh_plate_1"), "both on your plates: the first gate opens")
	h.call("_refresh_overlays")
	check(not h.map.is_blocked(Vector2i(6, 14)) and not h.map.is_blocked(Vector2i(23, 14)), "both gates slide away")
	await face_and_use(h, Vector2i(13, 5), "right", 0)
	check(tw.frozen > 0.0, "facing the glass, STILL holds your Reflection")
	tw.frozen = 0.0
	tw.actor.place(Vector2i(20, 5))
	await face_and_use(h, Vector2i(13, 5), "right", 1)
	check(tw.actor.cell == Vector2i(16, 5), "MATCH brings it back across from you")


func pool_data_test() -> void:
	var m := TownMap.load_file(PATH % "mirror_grove_pool")
	check(m.errors.is_empty(), "the Warden's Pool loads")
	if not m.errors.is_empty():
		return
	check(StoryText.load_file("res://data/story/chapter4_dialogue.json").check_map(m).is_empty(), "the Warden and the altar have words")
	var w: Dictionary = {}
	for n: Dictionary in m.npcs:
		if str(n.get("id", "")) == LanternScenes.WARDEN:
			w = n
	check(str(w.get("encounter", "")) == "lantern_warden" and int(w.get("level", 0)) == 34 and str(w.get("flag", "")) == "lantern_warden_defeated"
			and str(w.get("after_scene", "")) == LanternScenes.WARDEN_SCENE, "the Lantern Warden waits by the altar (Lv 34)")
	var start := Vector2i(10, 16)
	check(reachable(m, start, {}).has(Vector2i(12, 5)), "you can walk round the pool to the Warden")
	var hall := TownMap.load_file(PATH % "mirror_grove_hall")
	check(str(hall.warp_at(Vector2i(6, 0)).get("to", "")) == "mirror_grove_pool" and hall.spawns.has("from_pool"), "the Mirror Hall's last gate leads to the pool")
	check(Story.WARDEN_STONES.get("lantern_warden_defeated", "") == "soul", "beating the Lantern Warden wakes the Soul Stone")
	var db := ContentDB.load_default()
	check(db.is_valid() and db.encounters.has("lantern_warden") and db.get_encounter("lantern_warden").double, "the Lantern Warden is a double battle")


func pool_live_test() -> void:
	# the Warden's fall plays when you come back from the battle
	Story.set_flag(story, "mh_plate_3")
	Story.set_flag(story, "lantern_warden_defeated")
	Story.awaken_for_flag(story, "lantern_warden_defeated")
	(main.get("story_session") as Dictionary)["after_scene"] = {"kind": LanternScenes.WARDEN_SCENE, "lines": ["The Soul Stone flares."], "stone": "soul"}
	var p := await setup("mirror_grove_pool", "entrance")
	check(p != null and not LanternScenes.waiting(main), "the Warden's fall plays at the pool")
	if p == null:
		return
	check(not p.npcs.has(LanternScenes.WARDEN), "and the Warden is gone")
	# with GLOW your lamp never runs down
	Story.set_flag(story, LanternScenes.FLAG_GLOW)
	var mz := await setup("mirror_grove_maze", "entrance")
	if mz != null:
		var oil: GroveOil = mz.get("_oil")
		var before := oil.oil
		oil.step()
		check(oil.oil == before, "GLOW: in the Fog Maze your lamp never runs down")
	# home: every lantern lights at once
	var lw := await setup("lanternwick", "from_grove")
	check(lw != null and Story.has(story, "lw_relit"), "back in Lanternwick, the town relights")
	if lw != null:
		var lit := 0
		for pair: Array in lw.get("_overlays"):
			if str((pair[1] as Dictionary).get("show_if", "")) == "lw_relit" and (pair[0] as Sprite2D).visible:
				lit += 1
		check(lit >= 6, "the street lamps are lit (%d)" % lit)


func side_data_test() -> void:
	# STILL spots back in old places
	var tower := TownMap.load_file(PATH % "stopped_tower")
	var pend: Dictionary = tower.still_things[0] if not tower.still_things.is_empty() else {}
	check(str(pend.get("id", "")) == "tower_pendulum" and str(pend.get("show_if", "")) == "clock_warden_defeated"
			and str(tower.warp_at(Vector2i(10, 6)).get("to", "")) == "clockspire", "the Gear Hall's pendulum swings once time runs, over a hatch down to the plaza")
	var kogane := TownMap.load_file(PATH % "kogane_crossing")
	var wheel: Dictionary = kogane.still_things[0] if not kogane.still_things.is_empty() else {}
	check(str(wheel.get("id", "")) == "kogane_wheel" and (wheel.get("pauses", []) as Array).has("wheel_46_8")
			and str(kogane.warp_at(Vector2i(45, 8)).get("to", "")) == "kogane_wheel_cave", "Kogane's water wheel hides a cave behind it")
	var cave := TownMap.load_file(PATH % "kogane_wheel_cave")
	check(cave.errors.is_empty() and not cave.pickups.is_empty() and reachable(cave, Vector2i(6, 8), {}).has(Vector2i(4, 4)), "the Wheel Cave: a Star Salve you can reach")
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	check((wild["areas"] as Dictionary).has("kogane_wheel_cave"), "the Wheel Cave has its rare wild spot")
	var cable := TownMap.load_file(PATH % "windline_cable_trail")
	check(not cable.still_things.is_empty() and str(cable.still_things[0].get("id", "")) == "cable_windmill", "the windmill's vanes guard a ledge")
	# GLOW spots
	var maze := TownMap.load_file(PATH % "mirror_grove_maze")
	var hall := TownMap.load_file(PATH % "mirror_grove_hall")
	var shrine := TownMap.load_file(PATH % "kogane_shrine_hall")
	check(maze.glow_spots.size() == 1 and hall.glow_spots.size() == 1 and shrine.glow_spots.size() == 1, "spirit lanterns in the Fog Maze and the Mirror Hall, carved circles in the Kogane shrine")
	check(str(Journal.place("mirror_grove_hall").get("rift_needs", "")) == "mh_spirit_lit", "the Rift finds the Mirror Hall once its spirit lantern is lit")
	# the Lantern Festival
	var s := Story.new_story("Fest")
	var settings := {"clock": "game"}
	Story.set_flag(s, "lw_relit")
	LanternScenes.festival_check(s, settings)
	var any_fest := false
	for d in range(0, 8):
		s["day"] = d
		for minute in [60.0, 720.0, 1380.0]:
			s["clock"] = minute
			LanternScenes.festival_check(s, settings)
			if Story.has(s, LanternScenes.FESTIVAL_FLAG):
				any_fest = true
				check(d % 7 == 0 and WorldTime.night_amount(minute) > 0.5, "the festival is only on 7th nights (day %d, minute %d)" % [d, minute])
	check(any_fest, "there is a festival night")
	Story.set_flag(s, "lw_relit", false)
	LanternScenes.festival_check(s, settings)
	check(not Story.has(s, LanternScenes.FESTIVAL_FLAG), "no festival before the town is relit")


func side_live_test() -> void:
	# a GLOW spot: the Mirror Hall's spirit lantern
	Story.set_flag(story, LanternScenes.FLAG_GLOW)
	var h := await setup("mirror_grove_hall", "entrance")
	if h == null:
		return
	var g: GlowSpots = h.get("_glow")
	check(g != null and g.at(Vector2i(9, 20)) == "mh_spirit_lantern" and h.map.is_blocked(Vector2i(9, 20)), "the spirit lantern stands by the way in")
	await face_and_use(h, Vector2i(8, 20), "right", 0)
	check(Story.has(story, "mh_spirit_lit"), "GLOW lights it")
	# STILL: Kogane's water wheel
	var k := await setup("kogane_crossing", "from_wheel_cave")
	if k == null:
		return
	var st: StillThings = k.get("_still")
	check(st != null and k.map.is_blocked(Vector2i(46, 9)), "the turning wheel blocks its paddles")
	await face_and_use(k, Vector2i(46, 10), "up", 0)
	check(st.is_frozen("kogane_wheel") and not k.map.is_blocked(Vector2i(46, 9)) and not k.map.is_blocked(Vector2i(46, 8)), "STILL holds the wheel: you can step across it")


func maze_live_test() -> void:
	Story.set_flag(story, "lw_lights_returned")
	Story.set_flag(story, "lw_jun_memory")
	var w := await setup("lanternwick", "from_grove")
	check(w != null, "Lanternwick's south boardwalk opens")
	if w == null:
		return
	var mz := await setup("mirror_grove_maze", "entrance")
	check(mz != null, "the Fog Maze opens")
	if mz == null:
		return
	var oil: GroveOil = mz.get("_oil")
	check(oil != null and oil.oil == oil.max_oil, "you come in with a full lamp")
	var said := await face_and_use(mz, Vector2i(18, 26), "down")
	check(said.contains("light the old lantern") and Story.has(story, "mg_lamp_0_lit"), "you light the first lantern")
	check(oil.last == Vector2i(18, 26), "it becomes where you come back to")
	said = await face_and_use(mz, Vector2i(18, 26), "down")
	check(said.contains("top up"), "a lit lantern tops your lamp up")
	# run the lamp dry
	mz.player.place(Vector2i(16, 26))
	oil.oil = 2
	var r1 := oil.step()
	var r2 := oil.step()
	check(not r1 and r2, "the lamp runs out after its last drop")
	mz.call("_oil_ran_out")
	said = await drive(mz, 0)
	check(said.contains("goes out") and mz.player.cell == Vector2i(18, 26) and oil.oil == oil.max_oil, "in the dark you feel your way back to the last lantern, and refill")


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
	story = Story.new_story("Ch4 QA")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete", "sable_ink_warden_defeated",
			"pagoda_cleared", "kratos_joined", "ropeway_fixed", "skystep_haven_open", "skysteps_open", "rift_warden_defeated",
			"north_rail_open", "clock_warden_defeated"]:
		Story.set_flag(story, f)
	Story.awaken_for_flag(story, "sable_ink_warden_defeated")
	Story.awaken_for_flag(story, "rift_warden_defeated")
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	data_test()
	town_data_test()
	lagoon_data_test()
	journal_test()
	maze_data_test()
	hall_data_test()
	pool_data_test()
	side_data_test()
	await cave_test()
	await mire_test()
	await lagoon_live_test()
	await maze_live_test()
	await hall_live_test()
	await pool_live_test()
	await side_live_test()
	main.queue_free()
	await process_frame
	for p in [file, file + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("CHAPTER 4: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
