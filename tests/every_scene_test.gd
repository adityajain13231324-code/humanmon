extends SceneTree
## The whole-game sweep: plays through every part of the game the way a player would and checks that
## nothing breaks. It visits every Story map twice (early in the story, and with every map event
## done), walks up to and talks to every person, reads every sign, uses every door and route exit,
## checks that every person, sign and arrival spot can be reached on foot, fights every Story battle
## through the real battle screen (trainers, the Rival, the trust tests, the Ink Warden, a Blot and a
## wild hero in every wild area), plays every Arena battle, and opens and closes every menu and screen.
## Exact words and rules are checked by the focused tests; this one finds what breaks while playing.
## Run: godot --headless --max-fps 60 --path . -s res://tests/every_scene_test.gd
## (tools/check_everything.py runs it with all the other tests and also flags engine errors.)

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"
const DIRS := ["down", "up", "left", "right"]

var main: Control
var content: ContentDB
var story: Dictionary
var checks := 0
var failures := 0
var notes: Array[String] = []
var save_file := "user://every_scene_%d.json" % Time.get_ticks_usec()
var battles_seen: Dictionary = {}   # encounter id -> result


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func note(what: String) -> void:
	notes.append(what)
	print("  note: ", what)


# ------------------------------------------------------------------ the story states

func _flags_from_maps() -> Array[String]:
	var out: Array[String] = []
	for id in Story.MAPS:
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH % id))
		if not d is Dictionary:
			continue
		for n: Dictionary in (d as Dictionary).get("npcs", []):
			for k in ["hide_if", "show_if", "event_if", "victory_flag", "after_flag", "flag"]:
				if n.has(k) and str(n[k]) != "" and not out.has(str(n[k])):
					out.append(str(n[k]))
			for st: Dictionary in n.get("stages", []):
				for c in st.get("if", []):
					if not str(c).begins_with("!") and not out.has(str(c)):
						out.append(str(c))   # the latest stage: where people stand late in the story
		for w: Dictionary in (d as Dictionary).get("warps", []):
			if w.has("require_flag") and not out.has(str(w["require_flag"])):
				out.append(str(w["require_flag"]))
		for o: Dictionary in (d as Dictionary).get("overlays", []):
			if o.has("blocks") and o.has("show_if") and not out.has(str(o["show_if"])):
				out.append(str(o["show_if"]))   # late in the story, moving furniture (the library's shelves) has moved
			if o.has("blocks") and o.has("hide_if") and not out.has(str(o["hide_if"])):
				out.append(str(o["hide_if"]))   # late in the story, what blocked the way (rubble, fog, glass gates) is gone
		for g: Dictionary in (d as Dictionary).get("step_gaps", []):
			if g.has("bridged_if") and not out.has(str(g["bridged_if"])):
				out.append(str(g["bridged_if"]))   # late in the story, mended bridges are down
	return out


func _new_story(late: bool) -> Dictionary:
	var s := Story.new_story("Sweep")
	for f in ["intro_done", "start_thought", "route1_spar_complete"]:
		Story.set_flag(s, f)
	Story.give_starter(s, "iron_man")
	if late:
		for f in _flags_from_maps():
			Story.set_flag(s, f)
		for f in [RivalScenes.DONE_FLAG, WardenScenes.FLAG]:
			Story.set_flag(s, f)
	return s


func _use_story(s: Dictionary) -> void:
	story = s
	var progress := Progression.new_progress(content)
	progress["story"] = story
	main.set("progress", progress)
	main.set("wild_spawns", false)


# ------------------------------------------------------------------ driving the game

const KEYS := {"ui_cancel": KEY_ESCAPE, "ui_accept": KEY_Z}


## A real key press (the menus listen to keys and buttons, like a player's keyboard).
func _press(action: String) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = KEYS.get(action, KEY_ESCAPE)
		k.physical_keycode = k.keycode
		k.pressed = pressed
		Input.parse_input_event(k)
		await process_frame


func _overlay(w: Control) -> Node:
	for ch in w.get_children():
		if (ch.has_signal("finished") or ch.has_signal("dismissed")) and ch.is_inside_tree() and not ch.is_queued_for_deletion():
			return ch
	return null


func _is_battle(c: Node) -> bool:
	return c != null and c.has_method("_do_advance") and c.has_method("_do_action")


func _best_move(st: BattleState) -> String:
	var f := st.fighter(0)
	var best := ""
	var power := -1
	for mid in f.moves:
		var m := st.content.get_move(mid)
		if m != null and m.power > power and BattleEngine.check_action(st, {"kind": "move", "move": mid}) == "":
			best = mid
			power = m.power
	return best


## Plays a battle on the real battle screen until it closes: the strongest usable move each turn,
## the first healthy hero when one must be sent out, then Continue on the end screen.
func _finish_battle(b: Control, label: String) -> String:
	Engine.time_scale = 8.0
	var result := ""
	var turns := 0
	for _i in range(40000):
		if not is_instance_valid(b) or main.get("current") != b:
			break
		var st: BattleState = b.get("state")
		if st != null and st.result != "":
			result = st.result
		var mode := str(b.get("mode"))
		var idle := not bool(b.get("_busy"))
		if mode == "main" and idle:
			var mv := _best_move(st)
			turns += 1
			if mv == "" or turns > 150:
				b.call("_do_action", {"kind": "guard", "style": "block"} if mv == "" else {"kind": "move", "move": mv})
			else:
				b.call("_do_action", {"kind": "move", "move": mv})
		elif mode == "replace" and idle:
			for o: Dictionary in BattleEngine.team_options(st):
				if bool(o.get("enabled", false)):
					b.call("_do_replace", int(o["index"]))
					break
		elif mode == "end":
			if Time.get_ticks_msec() >= int(b.get("_end_lock_until")):
				b.call("_leave", false)
		else:
			b.call("_do_advance")
		await process_frame
	Engine.time_scale = 1.0
	check(not is_instance_valid(b) or main.get("current") != b, "%s: the battle ends and the screen closes (%d turns)" % [label, turns])
	check(turns <= 150, "%s: the battle ends within 150 turns" % label)
	return result


## Runs whatever is happening until the player is free on a map again: says every line, answers
## every question (NO / the last choice, or YES to the first question when `yes`), closes shops and
## menus with Esc, and plays any battle that starts. Returns what was said and where we ended up.
func _settle(yes := false, label := "") -> Dictionary:
	var heard: Array[String] = []
	var said_yes := false
	var battle := ""
	var esc_frames := 0
	for _i in range(6000):
		var cur: Node = main.get("current")
		if _is_battle(cur):
			var st: BattleState = cur.get("state")
			battle = st.encounter_id if st != null and st.encounter_id != "" else "wild/blot"
			battles_seen[battle] = await _finish_battle(cur, "%s (%s)" % [label, battle])
			continue
		var w := cur as OverworldScreen
		if w == null:
			await process_frame
			continue
		var ov := _overlay(w)
		if ov != null:
			esc_frames += 1
			if esc_frames % 12 == 0:
				await _press("ui_cancel")
			if esc_frames > 600:
				check(false, "%s: Esc closes the %s" % [label, ov.get_class() if ov.get_script() == null else ov.get_script().resource_path.get_file()])
				if ov.has_method("_close"):
					ov.call("_close", "") if ov is PauseMenu else ov.call("_close")
				esc_frames = 0
			await process_frame
			continue
		esc_frames = 0
		if w.dialog != null and bool(w.dialog.get("_choosing")):
			var q: Label = w.dialog.get("_label")   # the question counts as something said (e.g. "Leave the Pagoda?")
			if q != null and q.text != "" and not heard.has(q.text):
				heard.append(q.text)
			var n: int = (w.dialog.get("_choice_texts") as Array).size()
			var pick := 0 if (yes and not said_yes) else maxi(0, n - 1)
			said_yes = said_yes or yes
			w.dialog.emit_signal("_picked", pick)
		elif w.dialog != null and w.dialog.active:
			var l: Label = w.dialog.get("_label")
			if l != null and l.text != "" and not heard.has(l.text):
				heard.append(l.text)
			w.dialog.emit_signal("_next")
		elif not w.busy and not w.picker_open:
			# two quiet frames in a row: the player is free
			await process_frame
			if main.get("current") == w and not w.busy and not w.dialog.active and _overlay(w) == null:
				return {"w": w, "heard": heard, "battle": battle}
			continue
		await process_frame
	check(false, "%s: the game settles back to the map" % label)
	var last := main.get("current") as OverworldScreen
	return {"w": last, "heard": heard, "battle": battle}


func _open(map_id: String, spawn := "entrance") -> OverworldScreen:
	var m := TownMap.load_file(PATH % map_id)
	var name := spawn if m.spawns.has(spawn) else str(m.spawns.keys()[0]) if not m.spawns.is_empty() else ""
	var p: Array = m.spawn(name) if name != "" else [1, 1, "down"]
	story["map"] = map_id
	story["pos"] = [int(p[0]), int(p[1])]
	story["facing"] = str(p[2]) if p.size() > 2 else "down"
	story.erase("hp")
	main.call("show_overworld")
	await process_frame
	var r := await _settle(false, map_id + " arrival")
	var w := r["w"] as OverworldScreen
	if w != null and w.map.id != map_id:
		note("%s: arriving moved the player to %s (a scene sent them on)" % [map_id, w.map.id])
	return w if w != null and w.map.id == map_id else null


# ------------------------------------------------------------------ reaching things on foot

## Every cell the player can walk to from any arrival spot (hopping ledges the right way).
func _walkable_from_spawns(w: OverworldScreen) -> Dictionary:
	var seen := {}
	var todo: Array[Vector2i] = []
	for k in w.map.spawns:
		var p: Array = w.map.spawn(str(k))
		var c := Vector2i(int(p[0]), int(p[1]))
		if w.map.in_bounds(c) and not w.map.is_blocked(c) and not seen.has(c):
			seen[c] = true
			todo.append(c)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in DIRS:
			var dv: Vector2i = TownMap.DIRS[d]
			var n := c + dv
			if not w.map.in_bounds(n):
				continue
			if w.map.is_blocked(n):
				if w.map.ledge_dir(n) == d and w.map.in_bounds(n + dv) and not w.map.is_blocked(n + dv):
					n = n + dv
				else:
					continue
			if not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen


## Where to stand to talk to someone (or read something) at `target`: next to it, or across a counter.
func _stand_spot(w: OverworldScreen, target: Vector2i, reach: Dictionary, need_reach: bool) -> Array:
	for k in [1, 2, 3]:
		for d in DIRS:
			var dv: Vector2i = TownMap.DIRS[d]
			var c: Vector2i = target + dv * k
			if not w.map.in_bounds(c) or w.map.is_blocked(c) or not w.map.warp_at(c).is_empty():
				continue
			var who: Actor = w.call("_occupant", c)
			if who != null and who != w.player:   # the player isn't in their own way
				continue
			var across := true
			for j in range(1, k):
				if not w.map.is_counter(target + dv * j):
					across = false
			if not across or (need_reach and not reach.has(c)):
				continue
			return [c, TownMap.dir_name(-dv)]
	return []


# ------------------------------------------------------------------ the map sweep

func _sweep_map(map_id: String, late: bool) -> void:
	var tag := "%s (%s)" % [map_id, "late" if late else "early"]
	var w := await _open(map_id)
	check(w != null, tag + ": the map opens")
	if w == null:
		return
	check(w.map.errors.is_empty(), "%s: the map loads cleanly %s" % [tag, str(w.map.errors)])
	check(not w.map.is_blocked(w.player.cell), tag + ": you arrive on a walkable tile")
	var reach := _walkable_from_spawns(w)
	var plan := TownMap.load_file(PATH % map_id)   # the map's own lists (the screen can be replaced mid-sweep)
	# people
	var ids: Array = w.npcs.keys()
	var talked := 0
	for id in ids:
		w = main.get("current") as OverworldScreen
		if w == null or w.map.id != map_id:
			w = await _open(map_id)
			if w == null:
				return
			reach = _walkable_from_spawns(w)
		var a: Actor = w.npcs.get(id)
		if a == null or not is_instance_valid(a) or not a.visible:
			continue
		var spot := _stand_spot(w, a.cell, reach, true)
		if spot.is_empty():
			var any := _stand_spot(w, a.cell, reach, false)
			if late:
				check(false, "%s: %s can be walked up to" % [tag, id])
			else:
				note("%s: %s can't be reached on foot yet (fine if a later event opens the way)" % [tag, id])
			if any.is_empty():
				continue
			spot = any
		w.player.place(spot[0])
		w.player.face(str(spot[1]))
		w.call("_interact")
		var r := await _settle(false, "%s, talking to %s" % [tag, id])
		check((r["heard"] as Array).size() > 0 or str(r["battle"]) != "", "%s: %s says something" % [tag, id])
		talked += 1
	# signs
	var read := 0
	for s: Dictionary in plan.signs:
		w = main.get("current") as OverworldScreen
		if w == null or w.map.id != map_id:
			w = await _open(map_id)
			if w == null:
				return
		var cells: Array = s.get("cells", [])
		var spot: Array = []
		var reachable := false
		for c in cells:
			var cell := Vector2i(int(c[0]), int(c[1]))
			spot = _stand_spot(w, cell, reach, true)
			if not spot.is_empty():
				reachable = true
				break
		if spot.is_empty() and not cells.is_empty():
			spot = _stand_spot(w, Vector2i(int(cells[0][0]), int(cells[0][1])), reach, false)
		if late:
			check(reachable, "%s: sign '%s' can be walked up to" % [tag, s.get("id", "?")])
		if spot.is_empty():
			continue
		w.player.place(spot[0])
		w.player.face(str(spot[1]))
		w.call("_interact")
		var r := await _settle(false, "%s, sign %s" % [tag, s.get("id", "?")])
		check((r["heard"] as Array).size() > 0, "%s: sign '%s' has words" % [tag, s.get("id", "?")])
		read += 1
	# every exit and door: arrival spots on the other side are walkable and not on a way back
	var used := 0
	if not late:
		for warp: Dictionary in plan.warps:
			var from := Vector2i(int(warp["x"]), int(warp["y"]))
			if late == false and not reach.has(from) and not reach.has(from + Vector2i.DOWN):
				note("%s: the exit at %s to %s can't be reached on foot from an arrival spot" % [tag, str(from), warp["to"]])
			w = await _open(map_id)
			if w == null:
				return
			w.call("_warp", warp)
			var r := await _settle(false, "%s, exit to %s" % [tag, warp["to"]])
			var there := r["w"] as OverworldScreen
			if there == null:
				check(false, "%s: the exit to %s works" % [tag, warp["to"]])
				continue
			if there.map.id == map_id:
				check((r["heard"] as Array).size() > 0, "%s: a closed exit to %s explains why" % [tag, warp["to"]])
				continue
			check(there.map.id == str(warp["to"]), "%s: the exit at %s leads to %s" % [tag, str(from), warp["to"]])
			check(not there.map.is_blocked(there.player.cell), "%s: arriving in %s puts you on a walkable tile" % [tag, warp["to"]])
			used += 1
	print("%s: %d people, %d signs, %d exits" % [tag, talked, read, used])


# ------------------------------------------------------------------ battles from the map

func _map_battles() -> void:
	print("-- Story battles through the real screen --")
	_use_story(_new_story(false))
	for map_id in Story.MAPS:
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH % map_id))
		for n: Dictionary in (d as Dictionary).get("npcs", []):
			var ev := str(n.get("event", ""))
			if not ev in ["route_battle", "trust_battle", "route_boss"] and n.get("id") != RivalScenes.ACTOR:
				continue
			if str(n.get("hide_if", "")) != "":
				story["flags"].erase(str(n["hide_if"]))
			if str(n.get("show_if", "")) != "":
				Story.set_flag(story, str(n["show_if"]))   # the moment that brings them (e.g. a Stone waking)
			if str(n.get("event_if", "")) != "":
				Story.set_flag(story, str(n["event_if"]))  # the moment that opens their battle (Kratos: a Stone awake)
			var w := await _open(map_id)
			if w == null:
				check(false, "%s opens for %s's battle" % [map_id, n["id"]])
				continue
			var a: Actor = w.npcs.get(str(n["id"]))
			if a == null or not a.visible:
				note("%s is not on %s in an early story (a later event brings them)" % [n["id"], map_id])
				continue
			var spot := _stand_spot(w, a.cell, {}, false)
			if spot.is_empty():
				check(false, "there is somewhere to stand next to %s" % n["id"])
				continue
			w.player.place(spot[0])
			w.player.face(str(spot[1]))
			w.call("_interact")
			var r := await _settle(true, "battle with %s" % n["id"])
			check(str(r["battle"]) != "", "talking to %s and saying YES starts a battle" % n["id"])
			# a fresh story for the next one (wins change flags and the team)
			_use_story(_new_story(false))
	# a Blot on the town map
	var w := await _open(Story.TOWN)
	if w != null and not w.blots.is_empty():
		var blot: Actor = w.blots.values()[0]
		w.call("_start_encounter", blot)
		var r := await _settle(false, "a Blot in town")
		check(str(r["battle"]) != "", "walking into a Blot starts a battle")
	# a wild hero in every wild area
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	for area_id in (wild.get("areas", {}) as Dictionary):
		var area: Dictionary = wild["areas"][area_id]
		_use_story(_new_story(true))
		w = await _open(str(area.get("map", "")))
		if w == null:
			check(false, "wild area %s: its map opens" % area_id)
			continue
		var pool: Array = area.get("pool", [])
		var first: Variant = pool[0] if not pool.is_empty() else {}
		var hero := str((first as Dictionary).get("id", "")) if first is Dictionary else str(first)
		var cells: Array = w.get("_wild_cells")
		check(not cells.is_empty() and hero != "", "wild area %s has grass and heroes" % area_id)
		if cells.is_empty() or hero == "":
			continue
		var lv: Variant = area.get("level", 5)
		var level := int(lv[0]) if lv is Array else int(lv)
		var who: Actor = w.spawn_wild_at(hero, cells[0], level)
		check(who != null, "wild area %s: a wild %s can appear" % [area_id, hero])
		if who == null:
			continue
		w.call("_start_wild", who)
		var r := await _settle(false, "wild %s in %s" % [hero, area_id])
		check(str(r["battle"]) != "", "wild area %s: meeting a wild hero starts a battle" % area_id)


func _arena_battles() -> void:
	print("-- Arena battles --")
	for e: EncounterDef in content.encounters.values():
		if e.story_only:
			continue
		main.call("start_battle", ["iron_man", "thor"], e.id)
		await process_frame
		var b: Node = main.get("current")
		check(_is_battle(b), "Arena %s opens the battle screen" % e.id)
		if not _is_battle(b):
			continue
		var res := await _finish_battle(b, "Arena " + e.id)
		check(res != "", "Arena %s reaches a result" % e.id)


# ------------------------------------------------------------------ menus and screens

func _menus() -> void:
	print("-- Menus and screens --")
	_use_story(_new_story(true))
	var w := await _open(Story.TOWN)
	if w == null:
		check(false, "town opens for the menu checks")
		return
	for page in ["team", "bag", "journal", "dex", "map", "options", "save"]:
		w = main.get("current") as OverworldScreen
		if w == null:
			w = await _open(Story.TOWN)
		w.call("_open_menu")
		await process_frame
		await process_frame
		var menu: PauseMenu = w.menu
		check(menu != null, "the Esc menu opens (for %s)" % page)
		if menu == null:
			continue
		match page:
			"team", "bag":
				menu.call("_open_page", page)
			"journal":
				menu.call("_open_story_journal")
			"dex":
				menu.call("_open_journal")
			"map":
				menu.call("_open_world_map")
			"options":
				menu.call("_open_settings")
			"save":
				menu.call("_open_slots", "save")
		for _i in range(20):
			await process_frame
		# Esc backs out of everything, one layer at a time
		for _i in range(12):
			var cur := main.get("current") as OverworldScreen
			if cur != null and cur.menu == null and _overlay(cur) == null and not cur.busy:
				break
			await _press("ui_cancel")
			for _j in range(8):
				await process_frame
		var back := main.get("current") as OverworldScreen
		check(back != null and back.menu == null and not back.busy, "Esc closes the %s page and the menu" % page)
		if back == null:
			await _open(Story.TOWN)
	# Shops and the PC box, opened like the clerks and nurse open them
	var shops: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/shops.json"))
	for shop_id in (shops.get("shops", shops) as Dictionary):
		w = await _open(Story.TOWN)
		if w == null:
			continue
		w.call("_open_overlay", ShopScreen.new(), {"shop_id": str(shop_id)})
		for _i in range(20):
			await process_frame
		check(_overlay(w) is ShopScreen, "the %s shop opens" % shop_id)
		var r := await _settle(false, "shop " + str(shop_id))
		check(r["w"] != null and _overlay(r["w"]) == null, "Esc closes the %s shop" % shop_id)
	w = await _open(Story.TOWN)
	if w != null:
		w.call("_open_overlay", PcBoxScreen.new(), {})
		for _i in range(20):
			await process_frame
		check(_overlay(w) is PcBoxScreen, "the PC box opens")
		var r := await _settle(false, "PC box")
		check(r["w"] != null and _overlay(r["w"]) == null, "Esc closes the PC box")
	# Screens outside Story
	main.call("show_launch")
	await process_frame
	check(main.get("current") is TitleMenu, "the title screen opens")
	main.call("show_help")
	for _i in range(10):
		await process_frame
	main.call("close_help")
	await process_frame
	var settings: Control = main.call("open_settings", null)
	for _i in range(10):
		await process_frame
	check(settings != null, "OPTIONS opens from the title")
	await _press("ui_cancel")
	for _i in range(10):
		await process_frame
	var slots: Control = main.call("open_story_slots", "load", null)
	for _i in range(10):
		await process_frame
	check(slots != null, "LOAD GAME opens from the title")
	await _press("ui_cancel")
	for _i in range(10):
		await process_frame
	main.call("show_arena")
	await process_frame
	check(main.get("current") != null and main.get("current").get_script() != null, "the Arena opens")
	main.call("show_training_picker")
	await process_frame
	check(main.get("current") != null, "Training Mode opens")
	main.call("show_story_intro")
	for _i in range(30):
		await process_frame
	check(main.get("current") != null and main.get("current").get_script() != null and main.get("current").get_script().resource_path.ends_with("story_intro.gd"), "the new-story opening starts")
	main.call("show_launch")
	await process_frame


# ------------------------------------------------------------------ run

func _run() -> void:
	main = MAIN.instantiate()
	main.set("save_path", save_file)
	root.add_child(main)
	for _i in range(10):
		await process_frame
	var s: Dictionary = main.get("settings")
	for k in ["music_vol", "sfx_vol", "ambience_vol", "master_vol"]:
		if s.has(k):
			s[k] = 0
	content = main.get("content")
	check(content != null and content.errors.is_empty(), "all game data loads")
	var started := Time.get_ticks_msec()
	for late in [false, true]:
		print("-- Every map, %s in the story --" % ("late" if late else "early"))
		for map_id in Story.MAPS:
			var st := _new_story(late)
			if late and Pagoda.is_inside(map_id):
				# once the Pagoda is cleared its door stays shut (and standing on the roof walks you down), so the
				# Pagoda's late state is the climb itself: every floor won, the roof not yet
				Story.set_flag(st, Pagoda.CLEARED_FLAG, false)
			_use_story(st)
			await _sweep_map(map_id, late)
	await _map_battles()
	for id in ["route1_mara", "route1_kenji", "kogane_kaito", "trust_spider_man", "pedestal_kratos", "boss"]:
		check(battles_seen.has(id), "the %s battle was played from the map" % id)
	check(battles_seen.keys().any(func(k): return str(k).begins_with("rival_jun")), "Rival Jun's battle was played from the map")
	await _arena_battles()
	await _menus()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file))
	print("battles played: ", battles_seen)
	print("notes: %d (things that are fine but worth knowing)" % notes.size())
	print("EVERY SCENE: %d checks, %d failures (%.0f s)" % [checks, failures, (Time.get_ticks_msec() - started) / 1000.0])
	quit(1 if failures > 0 else 0)
