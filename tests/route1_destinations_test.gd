extends SceneTree
## godot --headless --path . -s tests/route1_destinations_test.gd

const MAP_PATH := "res://data/maps/%s.json"
const MAP_IDS := ["kogane_crossing", "kogane_clinic", "kogane_tea_stall", "sable_ink_cave", "windline_ridge"]
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", reason)


const KOGANE_WHEEL_WAY := [Vector2i(46, 8), Vector2i(46, 9), Vector2i(45, 8)]


func _cell(p: Array) -> Vector2i:
	return Vector2i(int(p[0]), int(p[1]))


func _run() -> void:
	var text := StoryText.load_file("res://data/story/route1_destinations_dialogue.json")
	check(text.errors.is_empty(), "Destination text loads")
	var route_wild: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	var wild_maps: Array = []
	for area in (route_wild as Dictionary).get("areas", {}).values():
		wild_maps.append(str(area.get("map", "")))

	for id: String in MAP_IDS:
		var m := TownMap.load_file(MAP_PATH % id)
		check(m.errors.is_empty(), id + " has well-formed map data")
		if not m.errors.is_empty():
			continue
		check(text.check_map(m).is_empty(), id + " NPCs and signs have real dialogue")
		var t := load(m.ground_path) as Texture2D
		check(t != null and t.get_size() == Vector2(m.width, m.height) * m.tile, id + " ground precisely matches collision")
		if not m.above_path.is_empty():
			var a := load(m.above_path) as Texture2D
			check(a != null and t != null and a.get_size() == t.get_size(), id + " foreground precisely matches ground")
		var e := _cell(m.spawn("entrance"))
		check(not m.is_blocked(e) and m.warp_at(e).is_empty(), id + " entry doesn't re-trigger its warp")
		check((id in wild_maps) == (id in ["sable_ink_cave", "windline_ridge"]) and m.blots.is_empty(), id + " follows its authored wild encounter policy")
		var occupied := {}
		for n: Dictionary in m.npcs:
			var p := Vector2i(int(n["x"]), int(n["y"]))
			occupied[p] = true
			var sprite := load("res://assets/overworld/people/%s.png" % n["sprite"]) as Texture2D
			check(sprite != null and sprite.get_size() == Vector2(96, 192), str(n["id"]) + " has a registered 3x4 32x48 actor sheet")
		for w: Dictionary in m.warps:
			var touch := Vector2i(int(w["x"]), int(w["y"]))
			if w["kind"] == "door":
				touch += Vector2i.DOWN
			check(e == touch or not m.find_path(e, touch, occupied).is_empty(), id + " reaches warp without blocking on NPC")
			if not w["to"] in MAP_IDS and not FileAccess.file_exists(MAP_PATH % str(w["to"])):
				# Route 1 itself lives in a separate change that can be tested after integration.
				continue
			var route := TownMap.load_file(MAP_PATH % str(w["to"]))
			check(route.errors.is_empty() and route.spawns.has(str(w["spawn"])), id + " leads to a real reciprocal spawn")
			check(not route.is_blocked(_cell(route.spawn(w["spawn"]))), id + " warp target is traversable")

	var kogane := TownMap.load_file(MAP_PATH % "kogane_crossing")
	var river_safe := true
	for y in kogane.height:
		for x in kogane.width:
			var p := Vector2i(x, y)
			# the water wheel's paddles (STILL lets you cross them, Chapter 4) and the cave mouth behind it
			if kogane.is_water(p) and not kogane.is_blocked(p) and not KOGANE_WHEEL_WAY.has(p):
				river_safe = false
	check(river_safe, "Kogane water stays blocked apart from bridge deck")
	# The big town has three bridges over the river: north road, main street, and the south lane.
	for deck: Vector2i in [Vector2i(47, 13), Vector2i(39, 34), Vector2i(37, 48)]:
		check(not kogane.is_blocked(deck) and kogane.terrain_at(deck) == "+", "Distinct bridge deck stays traversable and sounds like wood")
	for upper: Vector2i in [Vector2i(45, 12), Vector2i(49, 14), Vector2i(35, 46), Vector2i(39, 48)]:
		var lower := upper + Vector2i.DOWN
		check(not kogane.is_blocked(upper) and not kogane.is_blocked(lower), "Dry bank and deck remain usable at %s" % str(upper))
		check(kogane.rail_blocks_step(upper, lower) and kogane.rail_blocks_step(lower, upper),
			"Wooden railing blocks both ways at %s" % str(upper))
	for deck: Vector2i in [Vector2i(45, 13), Vector2i(49, 14), Vector2i(35, 47), Vector2i(39, 48)]:
		check(not kogane.rail_blocks_step(deck, deck + Vector2i.RIGHT),
			"Horizontal travel stays open on the deck at %s" % str(deck))
	# River by the wheel, house and inn walls (the Gemini inn starts at column 30; 29 is open grass), the well, paddy fences, lamp posts, a shrine lantern, a market stall
	# and a cherry tree are solid.
	var wheel: Dictionary = kogane.still_things[0] if not kogane.still_things.is_empty() else {}
	check(str(wheel.get("id", "")) == "kogane_wheel" and str(kogane.warp_at(Vector2i(45, 8)).get("to", "")) == "kogane_wheel_cave",
		"the turning wheel guards its paddles (STILL), and the cave mouth behind it is a way in")
	for c: Vector2i in [Vector2i(47, 8), Vector2i(5, 10), Vector2i(16, 9), Vector2i(30, 31),
			Vector2i(17, 37), Vector2i(4, 37), Vector2i(11, 45), Vector2i(9, 31), Vector2i(44, 12), Vector2i(57, 22),
			Vector2i(31, 38), Vector2i(54, 20)]:
		check(kogane.is_blocked(c), "Kogane scenery at %s can't be walked through" % str(c))
	var town_entry := _cell(kogane.spawn("entrance"))
	var residents := 0
	for n: Dictionary in kogane.npcs:
		var at := Vector2i(int(n["x"]), int(n["y"]))
		var reachable := false
		for d: Vector2i in TownMap.DIRS.values():
			if not kogane.is_blocked(at + d) and not kogane.find_path(town_entry, at + d).is_empty():
				reachable = true
		check(reachable and not kogane.is_blocked(at), str(n["id"]) + " stands on open ground you can walk up to")
		residents += 1
	check(residents >= 4, "Kogane has people outdoors, not just Ren (%d)" % residents)
	check(ResourceLoader.exists("res://assets/ambience/kogane_river.wav"), "Kogane has its own river and waterwheel sound")
	var fork := TownMap.load_file(MAP_PATH % "route1_fork")
	var mouth := fork.warp_at(Vector2i(4, 5))
	check(mouth.get("to") == "sable_ink_cave" and mouth.get("kind") == "door" and fork.warp_at(Vector2i(4, 6)).is_empty(), "Sable Ink Cave is entered by walking up into its painted mouth")

	var cave := TownMap.load_file(MAP_PATH % "sable_ink_cave")
	var boss: Dictionary = cave.npcs.front()
	var stand := Vector2i(int(boss["x"]), int(boss["y"]))
	var cave_entry := _cell(cave.spawn("entrance"))
	var blocked := {stand: true}
	check(boss.get("event") == "route_battle" and boss.get("encounter") == "boss" and int(boss["level"]) == 12, "Warden is a staged Lv12 fight, not a roaming spawn")
	check(not cave.find_path(cave_entry, stand + Vector2i.DOWN, blocked).is_empty(), "Player can approach the Warden")
	check(not cave.find_path(stand + Vector2i.DOWN, Vector2i(35, 23), blocked).is_empty(), "Player can turn around, avoid boss tile, and leave")
	var before := text.pick_talk("sable_ink_warden", {})
	var after := text.pick_talk("sable_ink_warden", {"sable_ink_warden_defeated": true})
	var before_battle := Progression.battle_options({"flags": {}}, ["iron_man"])
	var after_battle := Progression.battle_options({"flags": {"sable_ink_warden_defeated": true}}, ["iron_man"])
	var arena_battle := Progression.battle_options({"flags": {"transform_unlocked": true}}, ["iron_man"])
	check(not before_battle["specials"].has("transform"), "Story locks Transform before beating the Warden")
	check(after_battle["specials"].has("transform"), "A saved Warden victory unlocks Story Transform")
	check(arena_battle["specials"].has("transform"), "Arena keeps its separate Transform toggle")
	check(before != after and not before.get("lines", []).is_empty(), "Warden telegraphs Guard and has resolved-state text")

	var ridge := TownMap.load_file(MAP_PATH % "windline_ridge")
	var from := _cell(ridge.spawn("entrance"))
	check(not ridge.find_path(from, Vector2i(7, 3)).is_empty(), "Ridge can reach its overlook")
	var ridge_reward: Array = ridge.pickups.filter(func(p): return str(p.get("id", "")) == "windline_overlook_ether")
	check(ridge_reward.size() == 1 and not ridge.find_path(from, Vector2i(int(ridge_reward[0]["x"]), int(ridge_reward[0]["y"]))).is_empty(), "Ridge overlook ends in a reachable reward")
	check(ridge.is_blocked(Vector2i(19, 9)) and ridge.warp_at(Vector2i(19, 9)).is_empty(), "The construction barricade is real and does not teleport")
	check(ridge.is_blocked(Vector2i(12, 8)), "The scenery campfire does not share a walkable tile")

	var clinic := TownMap.load_file(MAP_PATH % "kogane_clinic")
	check(clinic.is_counter(Vector2i(8, 5)) and clinic.is_counter(Vector2i(8, 6)), "Clinic can be used across its two-row counter")
	check(text.pick_talk("kogane_mio", {}).get("event") == "nurse_heal", "Kogane uses the established clinic healing interaction")
	var tea_new := text.pick_talk("kogane_aya", {"comet_hollow_linked": true})
	check(tea_new.get("set", []).has("kogane_rubbing_read"), "Notch follow-up records a clue without adding an item")
	check(tea_new != text.pick_talk("kogane_aya", {"comet_hollow_linked": true, "kogane_rubbing_read": true}), "Tea stall follows up rather than repeating the reveal")

	print("Route 1 destinations: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
