extends SceneTree
## Story stages: people who move, hide or change what they say as the story goes on.
##   - the "stages" rule itself (OverworldScreen.npc_for_story): the last stage that matches wins
##   - every map, at every point of Chapter 1: people stand on walkable tiles you can reach,
##     never on top of each other, a door, an exit or an arrival spot, and wanderers can't walk onto one
##   - everyone you can see has something to say, and the healers, Mom and the Mart gift still work
## Run: "$G" --headless --path . -s res://tests/story_stages_test.gd
## The rules: docs/STORY_STAGES.md.

const PATH := "res://data/maps/%s.json"

## Chapter 1 in the order a player meets it (each point keeps the flags before it).
const MILESTONES := [
	["intro_done", "met_mom"],
	["has_starter", "mom_welcomed_starter", "got_gift"],
	["first_win"],
	["route1_spar_complete"],
	["rival_jun_1_done"],
	["spider_man_trusted"],
	["sable_ink_warden_defeated", "stone_awake_any"],
	["kratos_joined"],
	["pagoda_cleared"],
]

var checks := 0
var failures := 0


func _initialize() -> void:
	_rule()
	var states := _states()
	var text := StoryText.load_file()
	check(text.errors.is_empty(), "dialogue loads %s" % str(text.errors))
	for map_id in Story.MAPS:
		var map := TownMap.load_file(PATH % map_id)
		if not map.errors.is_empty():
			check(false, "%s loads" % map_id)
			continue
		for s in states:
			_check_map(map, s, text)
	_special_talk(text, states)
	print("STORY STAGES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _rule() -> void:
	var n := {"id": "t", "x": 1, "y": 1, "facing": "down", "move": "still", "after_flag": "a",
			"stages": [{"if": ["a"], "x": 2, "y": 2}, {"if": ["b"], "x": 3, "y": 3, "move": "wander", "radius": 1},
					{"if": ["c", "!b"], "move": "hidden"}]}
	var none := OverworldScreen.npc_for_story(n, {"flags": {}})
	check(none == n and not none.has("stage"), "no stage matches: the entry is used as it is")
	var one := OverworldScreen.npc_for_story(n, {"flags": {"a": true}})
	check(Vector2i(one["x"], one["y"]) == Vector2i(2, 2) and one["stage"] == 0 and not one.has("after_flag"), "a matching stage moves them and replaces after_flag")
	var two := OverworldScreen.npc_for_story(n, {"flags": {"a": true, "b": true}})
	check(Vector2i(two["x"], two["y"]) == Vector2i(3, 3) and two["move"] == "wander" and int(two["radius"]) == 1, "the last matching stage wins")
	var gone := OverworldScreen.npc_for_story(n, {"flags": {"a": true, "c": true}})
	check(gone["move"] == "hidden", "a stage can take someone off the map ('!flag' works too)")
	check(not (n as Dictionary).has("stage") and n["x"] == 1, "the map's own entry is never changed")


func _states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var flags := {}
	out.append(flags.duplicate())
	for step: Array in MILESTONES:
		for f in step:
			flags[f] = true
		out.append(flags.duplicate())
	var no_kratos := flags.duplicate()
	no_kratos.erase("kratos_joined")   # the Pagoda doesn't need Kratos
	out.append(no_kratos)
	return out


func _visible(n: Dictionary, flags: Dictionary) -> bool:
	if str(n.get("move", "")) == "hidden":
		return false
	if n.has("show_if") and not bool(flags.get(str(n["show_if"]), false)):
		return false
	if n.has("hide_if") and bool(flags.get(str(n["hide_if"]), false)):
		return false
	return true


func _cell(n: Dictionary, flags: Dictionary) -> Vector2i:
	if n.has("after_flag") and bool(flags.get(str(n["after_flag"]), false)):
		return Vector2i(int(n["after_x"]), int(n["after_y"]))
	return Vector2i(int(n["x"]), int(n["y"]))


func _special(map: TownMap, c: Vector2i) -> bool:
	if not map.warp_at(c).is_empty() or not map.door_at(c).is_empty():
		return true
	for sp in map.spawns.values():
		if c == Vector2i(int(sp[0]), int(sp[1])):
			return true
	return false


func _check_map(map: TownMap, flags: Dictionary, text: StoryText) -> void:
	var story := {"flags": flags}
	var people := {}
	var staged: Array[Dictionary] = []
	for base: Dictionary in map.npcs:
		var n := OverworldScreen.npc_for_story(base, story)
		if not _visible(n, flags):
			continue
		var c := _cell(n, flags)
		var tag := "%s %s (%s)" % [map.id, n["id"], ",".join(PackedStringArray(flags.keys()))]
		check(not people.has(c), "%s: nobody else stands on %s" % [tag, c])
		people[c] = true
		check(not text.pick_talk(str(n["id"]), flags).is_empty(), "%s has something to say" % tag)
		if n.has("stage"):
			staged.append(n)
	if staged.is_empty():
		return
	var start_spot: Array = map.spawns.values()[0]
	var start := Vector2i(int(start_spot[0]), int(start_spot[1]))
	for n in staged:
		var c := _cell(n, flags)
		var tag := "%s %s at stage %d" % [map.id, n["id"], int(n["stage"])]
		check(not map.is_blocked(c), "%s stands on a walkable tile" % tag)
		check(not _special(map, c), "%s doesn't stand on a door, exit or arrival spot" % tag)
		var others := people.duplicate()
		others.erase(c)
		var reach := false
		for d: Vector2i in TownMap.DIRS.values():
			var nb := c + d
			if map.is_blocked(nb) or others.has(nb):
				continue
			if nb == start or not map.find_path(start, nb, others).is_empty():
				reach = true
		check(reach, "%s can be walked up to and talked to" % tag)
		if str(n.get("move", "")) == "wander":
			var r := int(n.get("radius", 2))
			var safe := true
			for x in range(c.x - r, c.x + r + 1):
				for y in range(c.y - r, c.y + r + 1):
					var v := Vector2i(x, y)
					if (v - c).length() <= r and not map.is_blocked(v) and _special(map, v):
						safe = false
			check(safe, "%s can't wander onto a door, exit or arrival spot" % tag)


## People whose talk does something: the new lines must never get in its way.
func _special_talk(text: StoryText, states: Array[Dictionary]) -> void:
	for flags in states:
		var label := ",".join(PackedStringArray(flags.keys()))
		if bool(flags.get("has_starter", false)):
			check(str(text.pick_talk("nurse", flags).get("event", "")) == "nurse_heal", "Nurse Hana still heals (%s)" % label)
			check(str(text.pick_talk("kogane_mio", flags).get("event", "")) == "nurse_heal", "Mio still heals (%s)" % label)
			check(str(text.pick_talk("mom", flags).get("event", "")) == "heal", "Mom still lets you rest (%s)" % label)
	var first_home := {"has_starter": true, "first_win": true, "sable_ink_warden_defeated": true}
	check("mom_welcomed_starter" in (text.pick_talk("mom", first_home).get("set", []) as Array), "Mom's one-time welcome still comes first, even after later battles")
	var no_gift := {"has_starter": true, "sable_ink_warden_defeated": true}
	check(not (text.pick_talk("clerk", no_gift).get("items", {}) as Dictionary).is_empty(), "the Mart clerk's gift still comes first")
	var comet := {"has_starter": true, "comet_hollow_linked": true, "pagoda_cleared": true}
	check("kogane_rubbing_read" in (text.pick_talk("kogane_aya", comet).get("set", []) as Array), "Ayame still shows the rubbing first")
