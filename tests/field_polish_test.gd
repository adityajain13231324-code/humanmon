extends SceneTree
## The 2026-12-13 field polish: door openings, the dark cave, the smaller corner clock and Kratos at the ring.
## godot --headless --path . -s res://tests/field_polish_test.gd

var checks := 0
var failures := 0


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func _initialize() -> void:
	# --- every town door has a measured opening, inside the picture and next to its warp
	for id in ["hopewell_town", "kogane_crossing"]:
		var map := TownMap.load_file("res://data/maps/%s.json" % id)
		check(map.errors.is_empty(), id + " loads")
		var size := Vector2(map.width * map.tile, map.height * map.tile)
		for w: Dictionary in map.warps:
			if str(w.get("kind", "")) != "door":
				continue
			var cell := Vector2i(int(w["x"]), int(w["y"]))
			var f := DoorOpening.frame_at(id, cell)
			if str(w.get("to", "")) == "kogane_tea_stall":
				# an open counter: no door, its lamp warms up as you step up to it
				check(str(f.get("style", "")) == "counter", "the open tea stall counter lights up as you step in")
			check(not f.is_empty(), "%s door %s has an opening" % [id, cell])
			if f.is_empty():
				continue
			var d := DoorOpening.make(f, [])
			check(Rect2(Vector2.ZERO, size).encloses(d.rect) and d.rect.size.x >= 20 and d.rect.size.y >= 28, "%s door %s opening is a sensible size inside the map" % [id, cell])
			var near := Rect2(Vector2(cell) * map.tile - Vector2(40, 60), Vector2(map.tile + 80, map.tile + 70))
			if d.style == "counter":
				near = near.grow_side(SIDE_TOP, 20.0)   # the lit space is behind the counter, a little higher
			check(near.encloses(d.rect), "%s door %s opening sits over its warp" % [id, cell])
			check(d.style in ["swing", "double", "slide", "curtain", "counter"], "%s door %s has a known style" % [id, cell])
			d.free()
	# --- dark maps
	var cave := CaveLight.settings_for("sable_ink_cave")
	check(not cave.is_empty() and float(cave.get("darkness", 0)) > 0.5, "the Sable Ink Cave is dark")
	check(not (cave.get("player_light", {}) as Dictionary).is_empty(), "you carry a light in the cave")
	var map := TownMap.load_file("res://data/maps/sable_ink_cave.json")
	var kinds := {}
	for L: Dictionary in cave.get("lights", []):
		var at: Array = L["at"]
		check(at[0] >= 0 and at[1] >= 0 and at[0] < map.width * map.tile and at[1] < map.height * map.tile, "cave light inside the map")
		kinds[str(L.get("kind", ""))] = true
	check(kinds.has("crystal") and kinds.has("daylight") and kinds.has("shroom"), "crystals, mushrooms and the way out glow")
	check(CaveLight.settings_for("hopewell_town").is_empty() and CaveLight.settings_for("route1").is_empty(), "towns and routes are not dark maps")
	# --- Kratos waits at the ring from the start; his test opens once a Stone wakes
	var r1: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/route1.json"))
	for n: Dictionary in r1["npcs"]:
		if str(n["id"]) == "route1_kratos":
			check(not n.has("show_if") and str(n.get("event_if", "")) == "stone_awake_any", "Kratos always stands at the ring; his test needs an awake Stone")
			check(bool(n.get("between", false)) and int(n["x"]) == 7, "Kratos stands in the middle of the ring, between tiles 7 and 8")
	var k := Actor.new()
	k.cell = Vector2i(7, 6)
	k.between = true
	check(k.covers(Vector2i(7, 6)) and k.covers(Vector2i(8, 6)) and not k.covers(Vector2i(9, 6)) and not k.covers(Vector2i(6, 6)), "someone standing between two tiles takes up both")
	k.free()
	var text := StoryText.load_file("res://data/story/route1_dialogue.json")
	var before := text.pick_talk("route1_kratos", {})
	var after := text.pick_talk("route1_kratos", {"stone_awake_any": true})
	check(" ".join(before.get("lines", [])).contains("asleep"), "before any Stone wakes Kratos says the ring sleeps")
	check(" ".join(after.get("lines", [])).contains("Show me"), "after a Stone wakes Kratos sets his test")
	# --- walking pace and the corner clock size
	check(OverworldScreen.WALK_TICKS == 12 and OverworldScreen.RUN_TICKS < OverworldScreen.WALK_TICKS, "walking is 5 tiles a second, running faster")
	check(OverworldHud.BOX.size.x <= 100 and OverworldHud.BOX.size.y <= 30, "the corner clock is a small chip")
	print("FIELD POLISH: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
