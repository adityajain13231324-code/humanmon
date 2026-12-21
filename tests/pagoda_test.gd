extends SceneTree
## The Pagoda Trial and the new Kogane rooms (pack 10): pure rules and data, no screens.
## Rules: scripts/game/pagoda.gd. Maps: tools/make_pagoda_and_kogane_rooms.py. The real screens: pagoda_live.gd.
## godot --headless --path . -s res://tests/pagoda_test.gd
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)


func _map(id: String) -> TownMap:
	return TownMap.load_file("res://data/maps/%s.json" % id)


func _reach(m: TownMap, start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var q: Array[Vector2i] = [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if n.x >= 0 and n.y >= 0 and n.x < m.width and n.y < m.height and not seen.has(n) and not m.is_blocked(n):
				seen[n] = true
				q.append(n)
	return seen


func _run() -> void:
	var content := ContentDB.new()
	content.load_files(ContentDB.DEFAULT_FILES)
	_check(content.is_valid(), "Content loads")
	_floors(content)
	_town_door()
	_rules(content)
	_battles(content)
	_rooms()
	_assets()
	print("PAGODA: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Every floor: loads, is a Story map, the stairs and the guardian are set up the way the rules expect.
func _floors(content: ContentDB) -> void:
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	for i in Pagoda.MAPS.size():
		var id: String = Pagoda.MAPS[i]
		var m := _map(id)
		_check(m.errors.is_empty(), id + " loads")
		_check(Story.MAPS.has(id), id + " is a Story map")
		_check(m.indoor and m.music == "pagoda_climb", id + " is indoors with the climb music")
		_check(ResourceLoader.exists(m.ground_path), id + " has its picture")
		_check(not (wild.get("areas", {}) as Dictionary).has(id), id + " has no wild heroes")
		_check(m.spawns.has("entrance"), id + " has a way in")
		if m.errors.is_empty() == false or not m.spawns.has("entrance"):
			continue
		var sp: Array = m.spawn("entrance")
		var seen := _reach(m, Vector2i(int(sp[0]), int(sp[1])))
		var ups := 0
		var downs := 0
		for w: Dictionary in m.warps:
			var cell := Vector2i(int(w["x"]), int(w["y"]))
			var front := cell + (Vector2i.DOWN if str(w.get("dir", "up")) == "up" else Vector2i.UP)
			_check(str(w.get("kind", "")) == "door" and bool(w.get("quiet", false)), "%s stairs %s are quiet doors" % [id, cell])
			_check(seen.has(front), "%s stairs %s can be reached" % [id, cell])
			if str(w.get("to", "")) == Pagoda.TOWN:
				downs += 1
				_check(str(w.get("dir", "")) == "down" and str(w.get("spawn", "")) == Pagoda.DOOR_SPAWN, "%s: the way down leads out of the door" % id)
			else:
				ups += 1
				_check(i < Pagoda.MAPS.size() - 1 and str(w["to"]) == Pagoda.MAPS[i + 1], "%s: the stairs up lead to the next floor" % id)
				_check(str(w.get("require_flag", "")) == Pagoda.floor_flag(i) and str(w.get("blocked_line", "")) != "", "%s: the stairs up stay roped until the guardian is beaten" % id)
		_check(downs == 2, "%s has a way down (two tiles wide)" % id)
		_check(ups == (0 if Pagoda.is_roof(id) else 2), "%s has stairs up unless it is the roof" % id)
		var guardians := m.npcs.filter(func(n): return str(n.get("event", "")) == "pagoda_battle")
		_check(guardians.size() == 1, id + " has one guardian")
		if guardians.is_empty():
			continue
		var g: Dictionary = guardians[0]
		var fl: Dictionary = Pagoda.FLOORS[i]
		var cell := Vector2i(int(g["x"]), int(g["y"]))
		_check(str(g["id"]) == "pagoda_guardian_%d" % (i + 1) and str(g.get("actor_kind", "")) == "hero", id + " guardian stands as a hero")
		_check(int(g.get("level", 0)) == int(fl["level"]) and str(g.get("victory_flag", "")) == Pagoda.floor_flag(i), id + " guardian level and flag match the rules")
		_check(content.encounters.has(str(g.get("encounter", ""))) and (content.encounters[str(g["encounter"])] as EncounterDef).story_only, id + " guardian battle exists and never appears in the Arena")
		var hero_def: CharacterDef = content.get_character(str(fl["hero"]))
		_check(hero_def != null and hero_def.stone == str(fl["stone"]), id + " guardian is the floor's %s hero" % fl["stone"])
		_check(ResourceLoader.exists(str(g.get("sprite_path", ""))), id + " guardian's picture exists")
		_check(Color(str(g.get("glow", "#000"))).is_equal_approx(Stones.color(str(fl["stone"]))), id + " guardian glows in the Stone's colour")
		var talkable := false
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			talkable = talkable or seen.has(cell + d)
		_check(talkable, id + " guardian can be talked to")
		if Pagoda.is_roof(id):
			_check(str(g.get("hero", "")) == "minato" and int(g.get("join_level", 0)) == 20, "the roof guardian joins at Lv 20")
			_check(str(g.get("hide_if", "")) == Pagoda.CLEARED_FLAG, "and leaves the roof once he has joined")
			var gifts: Dictionary = g.get("items", {})
			_check(not gifts.is_empty() and gifts.keys().all(func(k): return content.items.has(str(k))), "the roof prize items exist")
		else:
			_check(not g.has("hero"), id + " guardian can't join you")
	var keeper := _map("pagoda_floor_1").npcs.filter(func(n): return str(n["id"]) == "pagoda_keeper")
	_check(keeper.size() == 1, "the keeper waits on the first floor")


## The Pagoda door in Kogane: barred until the Ink Warden is beaten, and you come back out in front of it.
func _town_door() -> void:
	var town := _map(Pagoda.TOWN)
	var door := {}
	for w: Dictionary in town.warps:
		if str(w.get("to", "")) == Pagoda.MAPS[0]:
			door = w
	_check(not door.is_empty(), "Kogane has a door into the Pagoda")
	_check(str(door.get("require_flag", "")) == Pagoda.OPEN_FLAG and str(door.get("blocked_line", "")).contains("barred"), "the door is barred until the Ink Warden is beaten")
	var out: Array = town.spawn(Pagoda.DOOR_SPAWN)
	_check(Vector2i(int(out[0]), int(out[1])) == Vector2i(int(Pagoda.DOOR_POS[0]), int(Pagoda.DOOR_POS[1])), "coming out puts you where the rules expect")
	_check(not town.is_blocked(Vector2i(int(out[0]), int(out[1]))), "in front of the door is walkable")
	_check(Vector2i(int(door.get("x", 0)), int(door.get("y", 0))) == Vector2i(int(out[0]), int(out[1])) + Vector2i.UP, "the door is right above that spot")
	_check(not DoorOpening.frame_at(Pagoda.TOWN, Vector2i(int(door.get("x", 0)), int(door.get("y", 0)))).is_empty(), "the Pagoda door opens on screen")
	_check(not town.buildings.any(func(b): return str(b.get("id", "")) == "kogane_pagoda"), "the Pagoda is not a closed building any more")


func _rules(content: ContentDB) -> void:
	var dex: Dictionary = HeroCodex.catalog(content)
	_check((dex["ids"] as Array).has("minato"), "Minato (the roof's prize) has a Humandex page")
	_check(str((dex["where"] as Dictionary).get("minato", [""])[0]).contains("Pagoda"), "his page says he is found at the Pagoda")
	_check(HeroCodex.entry("minato") != "", "Prof. Hale wrote a note about Minato")
	var s := Story.new_story("Climber")
	Story.give_starter(s, "iron_man")
	_check(not Pagoda.is_open(s), "closed before the Warden")
	Story.set_flag(s, Pagoda.OPEN_FLAG)
	_check(Pagoda.is_open(s) and Pagoda.lit_count(s) == 0, "open after the Warden, no lanterns lit")
	Story.set_flag(s, Pagoda.floor_flag(0))
	Story.set_flag(s, Pagoda.floor_flag(1))
	_check(Pagoda.lit_count(s) == 2 and Pagoda.floor_won(s, 1) and not Pagoda.floor_won(s, 2), "lanterns follow the floors won")
	# a save made inside comes back outside, climb forgotten
	s["map"] = "pagoda_floor_3"
	s["pos"] = [6, 10]
	var loaded := Story.clean(s.duplicate(true), content)
	_check(str(loaded["map"]) == Pagoda.TOWN and loaded["pos"] == Pagoda.DOOR_POS, "a save inside the Pagoda loads outside its door")
	_check(not Story.has(loaded, Pagoda.floor_flag(0)) and Story.has(loaded, Pagoda.OPEN_FLAG), "the climb is forgotten, the Warden is not")
	# the keeper's tea after floor 5: once per climb
	s["hp"] = {"iron_man": 3}
	var tea := Pagoda.after_win(s, Pagoda.HEAL_AFTER)
	_check(tea.size() == 3 and (s.get("hp", {}) as Dictionary).is_empty() and Story.has(s, Pagoda.HEALED_FLAG), "tea after floor 5 heals the team")
	s["hp"] = {"iron_man": 3}
	_check(Pagoda.after_win(s, Pagoda.HEAL_AFTER).is_empty() and not (s.get("hp", {}) as Dictionary).is_empty(), "only once per climb")
	_check(Pagoda.after_win(s, 1).is_empty(), "no tea after the other floors")
	# losing
	s["map"] = "pagoda_floor_2"
	var lost := Pagoda.after_loss(s)
	_check(lost.size() == 2 and str(s["map"]) == Pagoda.TOWN and s["pos"] == Pagoda.DOOR_POS, "a loss puts you outside the door")
	_check((s.get("hp", {}) as Dictionary).is_empty() and Pagoda.lit_count(s) == 0 and not Story.has(s, Pagoda.HEALED_FLAG), "healed, and the climb starts again")
	# floor 3 is a milestone: after its win, a loss picks the climb up on floor 4
	s["map"] = "pagoda_floor_3"
	Story.set_flag(s, Pagoda.floor_flag(0))
	Story.set_flag(s, Pagoda.floor_flag(1))
	Story.set_flag(s, Pagoda.floor_flag(2))
	Pagoda.after_win(s, Pagoda.MILESTONE)
	_check(Story.has(s, Pagoda.MILESTONE_FLAG), "beating the third guardian is a milestone")
	Pagoda.after_loss(s)
	_check(Pagoda.lit_count(s) == 3 and Pagoda.floor_won(s, 2) and not Pagoda.floor_won(s, 3), "after the milestone a loss keeps the first three lanterns")
	_check(Pagoda.enter_ask(s).contains("fourth floor") and Pagoda.leave_ask(s).contains("fourth floor"), "the door and the stairs say the climb picks up on floor 4")
	var reloaded := Story.clean(s.duplicate(true), content)
	_check(Pagoda.lit_count(reloaded) == 3, "the milestone survives a save and load")
	# the roof
	for i in Pagoda.MAPS.size() - 1:
		Story.set_flag(s, Pagoda.floor_flag(i))
	Story.set_flag(s, Pagoda.floor_flag(Pagoda.MAPS.size() - 1))
	Pagoda.after_win(s, Pagoda.MAPS.size() - 1)
	_check(Story.has(s, Pagoda.CLEARED_FLAG) and not Story.has(s, Pagoda.floor_flag(0)), "the roof win stays, the climb flags go")
	_check(Pagoda.lit_count(s) == Pagoda.MAPS.size(), "all six lanterns burn once the roof is won")
	_check(not Pagoda.is_open(s), "and the doors close")
	# Minato joins, or goes to the box
	_check(Story.recruit(s, "minato", 20) == "party" and Progression.level_of(s, "minato") == 20, "Minato joins the team at Lv 20")
	var full := Story.new_story("Full")
	Story.give_starter(full, "iron_man")
	for id in ["thor", "batman", "flash", "black_widow", "spider_man"]:
		Story.add_caught(full, id, 5, 10)
	_check((full["party"] as Array).size() == Story.MAX_PARTY, "a full team")
	_check(Story.recruit(full, "minato", 20) == "box", "with a full team Minato goes to the PC box")
	_check(Pagoda.background(0) == "pagoda_hall" and Pagoda.background(5) == "pagoda_roof", "the Pagoda's own battle backgrounds are used")


## A guardian battle is a real battle that no Stone can end.
func _battles(content: ContentDB) -> void:
	for f: Dictionary in Pagoda.FLOORS:
		var made := BattleEngine.create_battle(content, ["iron_man"], "pagoda_" + str(f["hero"]),
				{"story": true, "guardian": true, "enemy_level": int(f["level"])})
		var st: BattleState = made["state"]
		_check(st != null and (made["errors"] as Array).is_empty(), "the %s guardian battle starts" % f["hero"])
		if st == null:
			continue
		_check(st.guardian and BattleEngine.catch_problem(st, str(f["stone"])) == Pagoda.NO_CATCH, "%s can't be caught" % f["hero"])
		_check(st.clone().guardian, "the guardian mark survives a copy of the battle")
	var plain := BattleEngine.create_battle(content, ["iron_man"], "pagoda_hulk", {"story": true})
	_check(not (plain["state"] as BattleState).guardian, "battles are not guardian battles unless asked")
	var party := ["iron_man", "kratos"]
	var hp := {"iron_man": 0, "kratos": 7}
	var continued: BattleState = BattleEngine.create_battle(content, party, "pagoda_boba_fett", {"guardian": true, "hp": hp})["state"]
	_check(continued != null and continued.teams[0][0].hp == 0, "A knocked-out hero stays fainted for the next guardian")
	_check(continued != null and continued.fighter(0).def.id == "kratos" and continued.fighter(0).hp == 7,
		"The first healthy hero opens the guardian battle at their carried HP")
	var ordinary: BattleState = BattleEngine.create_battle(content, party, "pagoda_boba_fett", {"hp": hp})["state"]
	_check(ordinary != null and ordinary.fighter(0).def.id == "iron_man" and ordinary.fighter(0).hp == 1,
		"The ordinary Story HP floor still applies outside a guardian battle")
	# Move uses carry from floor to floor (owner, 2026-12-18)
	var k: Fighter = continued.fighter(0)
	var mid := ""
	for m in k.pp:
		if int(k.pp[m]) > 1:
			mid = str(m)
			break
	_check(mid != "", "Kratos has a move with uses to spend")
	var full_pp := int(k.pp.get(mid, 0))
	var spent: BattleState = BattleEngine.create_battle(content, party, "pagoda_loki",
			{"guardian": true, "hp": hp, "pp": {"kratos": {mid: 1}}})["state"]
	_check(spent != null and int(spent.fighter(0).pp[mid]) == 1, "A guardian battle starts with the uses left from the floor below")
	var greedy: BattleState = BattleEngine.create_battle(content, party, "pagoda_loki",
			{"guardian": true, "hp": hp, "pp": {"kratos": {mid: 999}}})["state"]
	_check(greedy != null and int(greedy.fighter(0).pp[mid]) == full_pp, "Carried uses never go above the move's full uses")
	var fresh: BattleState = BattleEngine.create_battle(content, party, "pagoda_loki", {"guardian": true, "hp": hp})["state"]
	_check(fresh != null and int(fresh.fighter(0).pp[mid]) == full_pp, "With nothing carried, moves start full")
	var s := Story.new_story("Climber")
	Story.give_starter(s, "iron_man")
	s[Pagoda.PP_KEY] = {"iron_man": {"x": 1}}
	Pagoda.after_win(s, 1)
	_check(s.has(Pagoda.PP_KEY), "Uses stay spent after an ordinary floor")
	Pagoda.after_win(s, Pagoda.HEAL_AFTER)
	_check(not s.has(Pagoda.PP_KEY), "The keeper's tea refills every move")
	s[Pagoda.PP_KEY] = {"iron_man": {"x": 1}}
	Pagoda.after_loss(s)
	_check(not s.has(Pagoda.PP_KEY), "A loss refills every move")
	var im_move := str(content.get_character("iron_man").moves[0])
	s[Pagoda.PP_KEY] = {"iron_man": {im_move: 1, "x": 1}}
	Pagoda.reset(s)
	_check(s.has(Pagoda.PP_KEY), "Leaving the Pagoda doesn't refill moves (only healing does)")
	var loaded := Story.clean(s.duplicate(true), content)
	_check(int((loaded.get(Story.PP_KEY, {}) as Dictionary).get("iron_man", {}).get(im_move, -1)) == 1 and not (loaded[Story.PP_KEY]["iron_man"] as Dictionary).has("x"),
			"Spent uses are kept in a save (unknown moves dropped)")
	# PP everywhere (owner, 2026-12-20): uses carry from battle to battle and only healing refills them.
	var w := Story.new_story("Walker")
	Story.give_starter(w, "iron_man")
	var b: BattleState = BattleEngine.create_battle(content, ["iron_man"], "pagoda_loki", {"story": true, "levels": {"iron_man": 10}})["state"]
	var used := str(b.fighter(0).pp.keys()[0])
	b.fighter(0).pp[used] = 0
	Story.keep_pp(w, b.teams[0], content)
	_check(int(w[Story.PP_KEY]["iron_man"][used]) == 0 and (w[Story.PP_KEY]["iron_man"] as Dictionary).size() == 1, "After a battle only the spent move is remembered")
	var next: BattleState = BattleEngine.create_battle(content, ["iron_man"], "pagoda_loki", {"story": true, "levels": {"iron_man": 10}, "pp": w[Story.PP_KEY]})["state"]
	_check(int(next.fighter(0).pp[used]) == 0, "The next battle starts with that move still spent")
	Story.clear_party_hp(w)
	_check(not w.has(Story.PP_KEY), "Healing the team refills every move")
	var floor1: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/pagoda_floor_1.json"))
	var guardian_level := 0
	for a: Dictionary in floor1.get("npcs", []):
		if str(a.get("event", "")) == "pagoda_battle":
			guardian_level = int(a["level"])
	_check(int(Pagoda.FLOORS[0]["level"]) == 11 and guardian_level == 11, "The first guardian is Lv 11 (owner, 2026-12-18)")


## The seven Kogane rooms: each town door leads in, and every way out leads back to a real spot in town.
func _rooms() -> void:
	var town := _map(Pagoda.TOWN)
	var rooms := ["kogane_home_1", "kogane_home_3", "kogane_home_10", "kogane_inn", "kogane_dojo", "kogane_bathhouse", "kogane_shrine_hall"]
	var text := StoryText.load_file()
	for id: String in rooms:
		var m := _map(id)
		_check(m.errors.is_empty() and Story.MAPS.has(id), id + " loads and is a Story map")
		_check(town.warps.any(func(w): return str(w.get("to", "")) == id and str(w.get("kind", "")) == "door"), "a Kogane door leads into " + id)
		_check(ResourceLoader.exists(m.ground_path), id + " has its picture")
		var outs := 0
		for w: Dictionary in m.warps:
			if str(w.get("to", "")) == Pagoda.TOWN:
				outs += 1
				_check(town.spawns.has(str(w.get("spawn", ""))), "%s leads back to %s" % [id, w.get("spawn", "")])
		_check(outs >= 1, id + " has a way out")
		for n: Dictionary in m.npcs:
			_check(text.section("npcs").has(str(n["id"])), "%s: %s has something to say" % [id, n["id"]])
			_check(ResourceLoader.exists("res://assets/overworld/people/%s.png" % n["sprite"]), "%s: %s has a picture" % [id, n["id"]])
		for s: Dictionary in m.signs:
			_check(text.section("signs").has(str(s["id"])), "%s: sign %s has text" % [id, s["id"]])
	for b: Dictionary in town.buildings:
		var line: Array = text.section("doors").get(str(b["id"]), [])
		_check(not line.is_empty(), "the closed %s has a line at its door" % b["id"])
		if str(b["id"]).begins_with("kogane_house_"):
			_check(str(line[0]).begins_with("Nobody's home"), "%s: nobody's home" % b["id"])


func _assets() -> void:
	for i in Pagoda.MAPS.size() - 1:
		_check(ResourceLoader.exists("res://assets/overworld/pagoda/%s_rope.png" % Pagoda.MAPS[i]), "floor %d has its rope picture" % (i + 1))
	var lanterns := load(PagodaScenes.LANTERNS) as Texture2D
	_check(lanterns != null and lanterns.get_width() == 132 and lanterns.get_height() == 64, "the climb meter has six lanterns, unlit and lit")
	for tag in ["", "_proud", "_serious"]:
		var face := load("res://assets/portraits/pagoda_keeper%s.png" % tag) as Texture2D
		_check(face != null and face.get_width() == 64, "the keeper has a face" + tag)
	for track in ["pagoda_climb", "pagoda_final_battle", "pagoda_floor_jingle"]:
		_check(ResourceLoader.exists("res://assets/music/%s.ogg" % track), track + " music is there")
	for sfx in ["pagoda_gong", "stairs_wood", "rope_drop", "tea_pour", "lantern_light"]:
		_check(ResourceLoader.exists("res://assets/sfx/%s.wav" % sfx), sfx + " sound is there")
