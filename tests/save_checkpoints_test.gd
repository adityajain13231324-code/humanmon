extends SceneTree
## Save and load at every point of the story (Chapters 1 to 3), and on every map.
##   "$G" --headless --path . -s res://tests/save_checkpoints_test.gd
##
## For each Journal step (data/story/journal.json) a story is built as it would be right after that step: its
## flags, a team that has grown, items, money, the Box, caught and seen heroes, visited places and the clock.
## Then, at every step:
##   1. it is written to a manual slot and read back: nothing lost, nothing doubled;
##   2. it goes through the autosave file (save, load): the same;
##   3. it is loaded on the real game screens: the player is on the saved map and tile, and the Journal shows the
##      same next step as before saving;
##   4. loading twice in a row changes nothing (no duplicated heroes, items or flags).
## It also saves on every Story map (every place a door or exit leads), because a map the save doesn't know
## sends the player back to Hopewell.

const MAIN := preload("res://scenes/boot/main.tscn")
const MAP_PATH := "res://data/maps/%s.json"

var main: Control
var content: ContentDB
var file := "user://save_checkpoints_%d.json" % Time.get_ticks_usec()
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	Engine.time_scale = 6.0
	main = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await process_frame
	content = main.get("content")
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["reduced_motion"] = true
	main.set("wild_spawns", false)
	maps_test()
	await checkpoints_test()
	await every_map_test()
	main.queue_free()
	await process_frame
	for p in DirAccess.get_files_at("user://"):
		if p.begins_with(file.get_file()):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + p))
	print("SAVE CHECKPOINTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## Every map a door or exit leads to must be a Story map, or a save made there can't be loaded.
func maps_test() -> void:
	var seen := {}
	for id in Story.MAPS:
		var m := TownMap.load_file(MAP_PATH % id)
		check(m.errors.is_empty(), "%s loads (%s)" % [id, str(m.errors)])
		for w: Dictionary in m.warps:
			var to := str(w.get("to", ""))
			if seen.has(to):
				continue
			seen[to] = true
			check(Story.MAPS.has(to), "%s (an exit from %s) is a Story map the save knows" % [to, id])


## The story as it is right after each Journal step, built up step by step.
func checkpoints() -> Array:
	var out: Array = []
	var s := Story.new_story("Saver")
	Story.set_flag(s, "intro_done")
	var party_plan := {"spider": ["spider_man", 12], "kratos": ["kratos", 30], "dio": ["dio_brando", 23]}
	var level := 5
	var day := 1
	for ch: Dictionary in Journal.data().get("chapters", []):
		for step: Dictionary in ch.get("steps", []):
			if bool(step.get("end", false)):
				continue
			var sid := str(step["id"])
			for cond in step.get("done", []):
				var first := str(cond).split("|")[0]
				if first.begins_with("visited:"):
					Story.note_visit(s, first.substr(8))
				elif first.begins_with("awake:"):
					pass
				elif not first.begins_with("!"):
					Story.set_flag(s, first)
					Story.awaken_for_flag(s, first)
			if sid == "lab":
				Story.give_starter(s, "thor")
			level += 2
			for id in s.get("party", []):
				(s["humanmons"] as Dictionary)[id] = {"level": mini(50, level + 1), "xp": 7 * level}
			if party_plan.has(sid):
				Story.recruit(s, str(party_plan[sid][0]), int(party_plan[sid][1]))
			if sid in ["goku", "warden", "rift"]:
				Story.add_caught(s, ["goku", "black_widow", "hulk"][["goku", "warden", "rift"].find(sid)], level, 10)
			(s["bag"] as Dictionary)["small_potion"] = 3 + level % 5
			(s["bag"] as Dictionary)["big_potion"] = level % 3
			Story.add_money(s, 120)
			Story.note_seen(s, "loki", str(step.get("where", "")))
			day += 1
			s["day"] = day
			s["clock"] = float((level * 97) % 1440) + 0.25
			s["play_seconds"] = 600.0 * level
			var where := str(step.get("where", Story.TOWN))
			var m := TownMap.load_file(MAP_PATH % where)
			var p: Array = m.spawn(m.spawns.keys()[0]) if not m.spawns.is_empty() else [Story.HOME[0], Story.HOME[1], "down"]
			s["map"] = where
			s["pos"] = [int(p[0]), int(p[1])]
			s["facing"] = str(p[2]) if p.size() > 2 else "down"
			var hp := {}
			for id in s.get("party", []):
				hp[id] = maxi(1, Progression.hp_at(content.get_character(str(id)).hp, Progression.level_of(s, str(id))) / 2)
			s["hp"] = hp
			out.append({"id": "%s.%s" % [ch["id"], sid], "story": s.duplicate(true)})
	# one more: the box is used (a hero sent to the Box)
	var boxed: Dictionary = (out.back() as Dictionary)["story"].duplicate(true)
	Story.add_caught(boxed, "flash", 20, 30)
	Story.add_caught(boxed, "deadpool", 20, 30)
	Story.add_caught(boxed, "gojo_satoru", 20, 30)
	Story.add_caught(boxed, "aerith_gainsborough", 20, 30)
	out.append({"id": "chapter3.box_in_use", "story": boxed})
	return out


func checkpoints_test() -> void:
	var slot := 0
	for cp: Dictionary in checkpoints():
		var id := str(cp["id"])
		var s: Dictionary = cp["story"]
		var clean := Story.clean(s.duplicate(true), content)
		var lost := diff(s, clean, false, true)
		check(lost.is_empty(), "%s: the save cleaner keeps everything (%s)" % [id, ", ".join(lost)])
		check(diff(clean, Story.clean(clean.duplicate(true), content)).is_empty(), "%s: cleaning twice changes nothing" % id)
		# 1. a manual slot
		slot = slot % StorySlots.MANUAL_COUNT + 1
		var err := StorySlots.write_slot(file, slot, s, content)
		check(err == "", "%s: writes to slot %d (%s)" % [id, slot, err])
		var entry := StorySlots.inspect_slot(file, slot, content)
		check(entry["status"] == "ready", "%s: slot %d reads back (%s)" % [id, slot, entry["status"]])
		lost = diff(clean, entry.get("story", {}))
		check(lost.is_empty(), "%s: slot %d has everything (%s)" % [id, slot, ", ".join(lost)])
		# 2. the autosave file
		var progress := Progression.new_progress(content)
		progress["story"] = s.duplicate(true)
		err = SaveGame.save_file(file, progress, StorySlots.valid_profile_payload.bind(content))
		check(err == "", "%s: autosave writes (%s)" % [id, err])
		var back := SaveGame.load_file(file, content, StorySlots.valid_profile_payload.bind(content))
		check(str(back["warning"]) == "", "%s: autosave loads without a warning (%s)" % [id, back["warning"]])
		lost = diff(clean, (back["progress"] as Dictionary).get("story", {}))
		check(lost.is_empty(), "%s: autosave has everything (%s)" % [id, ", ".join(lost)])
		# 3. load it on the real screens
		var step_before := str(Journal.next_step(clean).get("id", ""))
		err = str(main.call("load_story_slot", slot))
		check(err == "", "%s: the game loads slot %d (%s)" % [id, slot, err])
		var w := await ready_field()
		var now: Dictionary = (main.get("progress") as Dictionary).get("story", {})
		check(w != null and w.map.id == str(clean["map"]) and w.player.cell == Vector2i(int(clean["pos"][0]), int(clean["pos"][1])),
			"%s: loaded on %s %s (got %s %s)" % [id, clean["map"], str(clean["pos"]), w.map.id if w else "?", str(w.player.cell) if w else "?"])
		check(str(Journal.next_step(now).get("id", "")) == step_before, "%s: the Journal still says '%s' after loading (says '%s')" % [id, step_before, str(Journal.next_step(now).get("id", ""))])
		lost = diff(clean, now, true)
		check(lost.is_empty(), "%s: the loaded game has everything (%s)" % [id, ", ".join(lost)])
		# 4. load again: nothing doubles
		err = str(main.call("load_story_slot", slot))
		w = await ready_field()
		var again: Dictionary = (main.get("progress") as Dictionary).get("story", {})
		lost = diff(now, again, true)
		check(lost.is_empty(), "%s: loading twice changes nothing (%s)" % [id, ", ".join(lost)])
		var party: Array = again.get("party", [])
		var box: Array = again.get("box", [])
		var dupes := party.filter(func(x) -> bool: return box.has(x) or party.count(x) > 1)
		check(dupes.is_empty(), "%s: no hero is in the team twice or in the team and the Box (%s)" % [id, str(dupes)])
	print("checkpoints: %d story points saved and loaded" % checkpoints().size())


## Saves standing on every Story map (at its first arrival spot) and loads back onto it.
func every_map_test() -> void:
	var base: Dictionary = (checkpoints().back() as Dictionary)["story"]
	var count := 0
	for id in Story.MAPS:
		var m := TownMap.load_file(MAP_PATH % id)
		if m.spawns.is_empty():
			continue
		if Pagoda.is_inside(id):
			# by design a Pagoda climb never survives a reload: you load outside its door (scripts/game/pagoda.gd)
			var ps := base.duplicate(true)
			ps["map"] = id
			ps["pos"] = [int(m.spawn(m.spawns.keys()[0])[0]), int(m.spawn(m.spawns.keys()[0])[1])]
			StorySlots.write_slot(file, 1, ps, content)
			var pg: Dictionary = StorySlots.inspect_slot(file, 1, content).get("story", {})
			check(not Pagoda.is_inside(str(pg.get("map", ""))) and Story.MAPS.has(str(pg.get("map", ""))),
				"saving inside %s loads outside the Pagoda (got %s)" % [id, pg.get("map", "?")])
			count += 1
			continue
		var p: Array = m.spawn(m.spawns.keys()[0])
		var s := base.duplicate(true)
		s["map"] = id
		s["pos"] = [int(p[0]), int(p[1])]
		var err := StorySlots.write_slot(file, 1, s, content)
		var entry := StorySlots.inspect_slot(file, 1, content)
		var got: Dictionary = entry.get("story", {})
		check(err == "" and str(got.get("map", "")) == id and same(got.get("pos"), s["pos"]),
			"saving on %s at %s loads back there (got %s %s)" % [id, str(s["pos"]), got.get("map", "?"), str(got.get("pos", "?"))])
		count += 1
	print("every map: %d maps saved and loaded" % count)


func ready_field() -> OverworldScreen:
	for i in 1200:
		await process_frame
		var c: Variant = main.get("current")
		if c == null or not is_instance_valid(c):
			continue
		var w := c as OverworldScreen
		if w == null:
			continue
		if w.dialog.active:
			if bool(w.dialog.get("_choosing")):
				w.dialog.emit_signal("_picked", 1)
			else:
				w.dialog.emit_signal("_next")
			continue
		if not w.busy:
			return w
	return null


## What differs between two stories. `live`: the game is running, so the clock and play time move, arriving on a
## map may mark it visited, set its "arrival seen" flag and uncover its fog of war; only losses count. `raw`: `a` is a hand-built story,
## so empty lists, zero items and the Box defaults the loader fills in don't count.
func diff(a: Dictionary, b: Dictionary, live := false, raw := false) -> Array[String]:
	var out: Array[String] = []
	var skip := ["play_seconds", "clock", "day", "fog", "last_outdoor"] if live else []
	if raw:
		skip.append_array(["box_slots", "box_names"])
	for k in a:
		if skip.has(k):
			continue
		if k == "flags":
			for f in a["flags"]:
				if not bool((b.get("flags", {}) as Dictionary).get(f, false)):
					out.append("flag %s lost" % f)
			if not live:
				for f in b.get("flags", {}):
					if not bool((a["flags"] as Dictionary).get(f, false)):
						out.append("flag %s appeared" % f)
		elif live and k == "visited":
			for v in a[k]:
				if not (b.get(k, []) as Array).has(v):
					out.append("visited %s lost" % v)
		elif raw and k == "bag":
			for item in a[k]:
				if int(a[k][item]) > 0 and int((b.get(k, {}) as Dictionary).get(item, 0)) != int(a[k][item]):
					out.append("bag %s: %d -> %d" % [item, int(a[k][item]), int((b.get(k, {}) as Dictionary).get(item, 0))])
		elif raw and (a[k] is Dictionary or a[k] is Array) and a[k].is_empty() and b.get(k) == null:
			continue
		elif not same(a[k], b.get(k)):
			out.append("%s: %s -> %s" % [k, str(a[k]).left(100), str(b.get(k)).left(100)])
	for k in b:
		if not a.has(k) and not skip.has(k) and not (live and k == "visited"):
			out.append("%s appeared: %s" % [k, str(b[k]).left(100)])
	return out


func same(a: Variant, b: Variant) -> bool:
	if (typeof(a) in [TYPE_INT, TYPE_FLOAT]) and (typeof(b) in [TYPE_INT, TYPE_FLOAT]):
		return is_equal_approx(float(a), float(b))
	if a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			return false
		for i in (a as Array).size():
			if not same(a[i], b[i]):
				return false
		return true
	if a is Dictionary and b is Dictionary:
		if (a as Dictionary).size() != (b as Dictionary).size():
			return false
		for k in a:
			if not (b as Dictionary).has(k) or not same(a[k], b[k]):
				return false
		return true
	return a == b
