extends SceneTree
## Drives the real Training picker and verifies the new fighters without changing Story encounters.
const MAIN := preload("res://scenes/boot/main.tscn")
const IDS := ["naruto", "sasuke", "kakashi", "itachi", "madara", "minato", "rock_lee", "gaara"]
var checks := 0
var failures := 0
var main: Control


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _count(events: Array, kind: String, side: int) -> int:
	return events.filter(func(e: Dictionary): return e["type"] == kind and int(e.get("side", -1)) == side).size()


func _registry(db: ContentDB) -> void:
	check(db.is_valid(), "Content load: %s" % str(db.errors))
	if not db.is_valid():
		return
	var uid := {}
	# Story: five Shinobi live in the Bamboo Grove (and only there); the other three never appear wild
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	var wild_maps := {}
	for area: Dictionary in wild["areas"].values():
		for p: Dictionary in area["pool"]:
			wild_maps.get_or_add(str(p["id"]), []).append(str(area["map"]))
	const GROVE := ["naruto", "rock_lee", "sasuke", "kakashi", "itachi"]
	for id: String in IDS:
		var d := db.get_character(id)
		check(d != null and ContentDB.ROSTER.has(id), id + " is selectable")
		if d == null:
			continue
		check(d.moves.size() == 4 and d.special_moves.size() == 1 and d.special_group == "jutsu", id + " has four regular moves and a signature jutsu")
		check(FighterSprite.check_sheet(load(d.sheet)).is_empty() and (load(d.sheet) as Texture2D).get_size() == Vector2(768, 512), id + " has native HD battle model")
		check((load(d.field_sheet) as Texture2D).get_size() == Vector2(96, 192), id + " has field look")
		var homes: Array = wild_maps.get(id, [])
		if GROVE.has(id):
			check(homes == ["kogane_bamboo_grove"] and not Story.STARTERS.has(id), "Story: %s is wild only in the Bamboo Grove (%s)" % [id, homes])
		else:
			check(homes.is_empty() and not Story.STARTERS.has(id), "No automatic Story spawn: " + id)
		var result := BattleEngine.create_battle(db, [id], "first_fight", {"levels": {id: 1}, "enemy_level": 1})
		check((result["errors"] as Array).is_empty(), id + " enters a level-1 Arena battle")
		var state := result["state"] as BattleState
		if state == null:
			continue
		check(state.fighter(0).moves.size() == 4 and state.fighter(0).special_moves.size() == 1, id + " can use all moves in Arena at level 1")
		for mid: String in d.moves + d.special_moves:
			check(not uid.has(mid), mid + " uniquely registered")
			uid[mid] = true
			var m := db.get_move(mid)
			check(not m.full_name.is_empty() and m.name.length() <= 12, mid + " full/compact card titles")
			var combat := state.clone()
			var action := {"kind": "move" if d.moves.has(mid) else "special_move", "move": mid}
			var pp: int = combat.fighter(0).pp[mid]
			check(BattleEngine.check_action(combat, action).is_empty(), mid + " is a legal action")
			var ev := BattleEngine.take_turn(combat, action)
			check(_count(ev, "move", 0) == 1 and combat.fighter(0).pp[mid] == pp - 1, mid + " executes and spends exactly one PP")
			check(combat.turn == 2 and _count(ev, "damage", 1) <= 1, mid + " uses the existing one-turn, one-hit damage rules")
	check(uid.size() == 40, "Exact 8 × 5 integration")
	var gaara := BattleEngine.create_battle(db, ["gaara"], "first_fight")["state"] as BattleState
	var sasuke := BattleEngine.create_battle(db, ["sasuke"], "first_fight")["state"] as BattleState
	var enemy_hp := gaara.fighter(1).hp
	var result := BattleEngine.take_turn(gaara, {"kind": "move", "move": "gaara_sand_shield"})
	check(gaara.fighter(0).guarding and gaara.fighter(1).hp < enemy_hp and _count(result, "damage", 0) == 1, "Sand Shield braces against enemy and chips")
	result = BattleEngine.take_turn(sasuke, {"kind": "move", "move": "sasuke_sharingan_read"})
	check(sasuke.fighter(0).countering and _count(result, "counter", 1) == 1, "Sharingan counter uses the existing return-hit rule")


func _press_title(view: Control, label: String) -> bool:
	for b in (view.get("_menu_area") as Control).get_children():
		if b is Button and b.text.to_upper() == label and not b.disabled:
			b.pressed.emit()
			return true
	return false


func _frames(n := 3) -> void:
	for i in n:
		await process_frame


func _render(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var out := OS.get_environment("HUMANMON_TEST_ARTIFACTS")
	if out.is_empty():
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name + ".png")) == OK, "Captured " + name)


func _exercise() -> void:
	main.call("show_training_picker")
	await _frames()
	var picker: Control = main.get("current")
	check(int(picker.call("_page_count")) == 8, "65 entries fit eight pages")
	picker.call("_set_roster_page", 3, true)
	var rows: Array = picker.get("_rows")
	var gaara: Button
	for r: Dictionary in rows:
		if r["id"] == "gaara":
			gaara = r["main"]
	check(gaara != null and gaara.visible, "Final fighter is reachable on page 4")
	if gaara == null:
		return
	gaara.grab_focus()
	gaara.pressed.emit()
	await _frames(10)
	check((picker.get("party") as Array) == ["gaara"] and picker.get("_field_preview") != null, "Picker displays Gaara in battle and overworld sizes")
	await _render("shinobi-arena-portrait")
	(picker.get("_start") as Button).pressed.emit()
	await _frames()
	var battle: Control = main.get("current")
	for i in 240:
		if battle.get("mode") == "main":
			break
		battle.call("_do_advance")
		await process_frame
	var s := battle.get("state") as BattleState
	check(s != null and s.training and s.fighter(0).def.id == "gaara", "A real practice session starts")
	if s == null or battle.get("mode") != "main":
		return
	check(_press_title(battle, "SPECIAL") and _press_title(battle, "JUTSU"), "Gaara's signature submenu is reachable, not Batmobile")
	await _render("shinobi-signature-menu")
	check(_press_title(battle, "SAND BURIAL"), "Gaara's finisher is playable from the card")
	for i in 640:
		if battle.get("mode") == "main":
			break
		battle.call("_do_advance")
		await process_frame
	check(battle.get("mode") == "main" and s.turn == 2 and s.fighter(1).hp == s.fighter(1).max_hp, "Returns after one move; dummy keeps all HP")
	main.call("ambience_stop")
	main.call("music", "")


func _run() -> void:
	root.unfocusable = true
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", "user://shinobi-roster-qa-%d.json" % OS.get_process_id())
	root.add_child(main)
	await _frames()
	var db: ContentDB = main.get("content")
	_registry(db)
	if db.is_valid():
		(main.get("settings") as Dictionary)["text_speed"] = "instant"
		await _exercise()
	main.queue_free()
	await _frames()
	print("SHINOBI ROSTER QA: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
