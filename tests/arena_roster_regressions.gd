extends SceneTree
## Godot --headless --path . --script res://tests/arena_roster_regressions.gd
const MAIN := preload("res://scenes/boot/main.tscn")
const NEW_MOVES := {"kratos":["leviathan_cleave","frost_throw","spartan_shield_bash","blades_of_chaos_cyclone"],"aerith_gainsborough":["tempest_orb","arcane_ward","healing_wind","great_gospel"],"goku":["meteor_rush","ki_blast_volley","instant_transmission_strike","kamehameha"],"loki":["illusion_daggers","mirror_ambush","arcane_scepter_blast","jotun_mischief_storm"],"boba_fett":["ee3_burst","wrist_flamethrower","jetpack_missile","seismic_charge"],"darth_vader":["saber_throw","force_choke","imperial_cleave","sith_storm"],"dio_brando":["knife_barrage","space_ripper","muda_barrage","za_warudo_road_roller"],"hulk":["thunderclap","boulder_hurl","gamma_charge","worldbreaker_smash"],"gojo_satoru":["lapse_blue","reversal_red","hollow_purple","unlimited_void"]}
const TEAM_PANEL := Rect2(10, 42, 250, 286)
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await process_frame
	await _frames(2)


func _mouse(arena: Control, local: Vector2, button: MouseButton) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.position = root.get_final_transform() * arena.get_global_transform_with_canvas() * local
		ev.global_position = ev.position
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await process_frame
	await _frames(2)


func _click(arena: Control, button: Button) -> void:
	await _mouse(arena, button.position + button.size * 0.5, MOUSE_BUTTON_LEFT)


func _visible_rows(arena: Control) -> Array:
	return (arena.get("_rows") as Array).filter(func(r: Dictionary) -> bool: return (r["main"] as Button).visible)


func _visible_ids(arena: Control) -> Array:
	return _visible_rows(arena).map(func(r: Dictionary) -> String: return str(r["id"]))


func _check_layout(arena: Control) -> void:
	var pager: Button = arena.get("_page_next")
	_check(TEAM_PANEL.encloses(Rect2(pager.position, pager.size)), "pager stays inside the roster card (%s size %s)" % [pager.position, pager.size])
	for row: Dictionary in _visible_rows(arena):
		for key in ["main", "up"]:
			var btn: Button = row[key]
			_check(TEAM_PANEL.encloses(Rect2(btn.position, btn.size)) and btn.position.y + btn.size.y <= pager.position.y, "row %s (%s) stays above the pager and within its card (%s size %s)" % [row["id"], key, btn.position, btn.size])


func _validation(content: ContentDB) -> void:
	_check(content.is_valid(), "Arena data loads: %s" % ", ".join(content.errors))
	_check(ContentDB.ROSTER.size() >= 18, "the existing nine and the new nine are visible in the registry")
	_check(Story.STARTERS == ["iron_man", "captain_america", "thor"], "Story starters did not change")
	var wild_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	var meadow: Array = wild_data["areas"]["north_meadow"]["pool"]
	for id: String in NEW_MOVES:
		var d: CharacterDef = content.get_character(id)
		_check(d != null, "%s has a character record" % id)
		if d == null:
			continue
		_check(Array(d.moves) == NEW_MOVES[id], "%s has the exact pack move IDs" % id)
		_check(Progression.moves_at(d, 1).size() == 2 and Progression.moves_at(d, 12).size() == 4, "%s unlocks two moves at level 1 and four at level 12" % id)
		_check(not meadow.any(func(entry: Dictionary) -> bool: return str(entry["id"]) == id), "%s is not added to the early Story pool" % id)
		for sheet in [d.sheet, d.sheet_transform]:
			var tex := load(str(sheet)) as Texture2D
			_check(FighterSprite.check_sheet(tex) == "", "%s has a usable base/form sheet" % id)
		var result := BattleEngine.create_battle(content, [id], "first_fight", {"specials": ["transform"], "levels": {id: 12}})
		var battle: BattleState = result["state"]
		_check(battle != null and BattleEngine.check_action(battle, {"kind": "transform"}) == "", "%s enters Arena and can transform when enabled" % id)
		if battle != null:
			var defs := BattleEngine.move_options(battle)
			_check(defs.size() == 4, "%s exposes the whole kit at level 12" % id)
			BattleEngine.take_turn(battle, {"kind": "transform"})
			_check(battle.fighter(0).transformed, "%s actually transforms" % id)


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var main: Control = MAIN.instantiate()
	main.set("save_path", "user://arena_roster_regression_%d.json" % Time.get_ticks_usec())
	root.add_child(main)
	await _frames(3)
	var content: ContentDB = main.get("content")
	_validation(content)
	main.call("show_arena")
	await _frames(3)
	var arena: Control = main.get("current")
	var expected_first := ContentDB.ROSTER.slice(0, 9)
	var expected_second := ContentDB.ROSTER.slice(9, 18)
	var ordered_team: Array = (arena.get("party") as Array).duplicate()
	_check(_visible_ids(arena) == expected_first, "one screen contains exactly nine original fighters")
	_check(arena.get("_roster_page") == 0 and (arena.get("_page_prev") as Button).disabled, "page 1 starts with Prev disabled")
	_check_layout(arena)

	await _key(KEY_PAGEDOWN)
	_check(_visible_ids(arena) == expected_second, "Page Down reveals the nine new fighters")
	_check((root.gui_get_focus_owner() as Button).get_meta("id") == expected_second[0], "focus follows to a visible first row on the new page")
	_check((arena.get("party") as Array) == ordered_team, "paging does not alter six-slot team order")
	_check_layout(arena)
	if DisplayServer.get_name() != "headless":
		var screen_path := OS.get_environment("HUMANMON_ROSTER_SCREENSHOT")
		if not screen_path.is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(screen_path)

	await _mouse(arena, Vector2(492, 115), MOUSE_BUTTON_WHEEL_UP)
	_check(arena.get("_roster_page") == 1, "wheel over fights does not change roster page")
	await _key(KEY_PAGEUP)
	var rows: Array = arena.get("_rows")
	await _click(arena, rows[5]["main"])
	_check((arena.get("party") as Array).size() == 5, "mouse can free a slot on the original page")
	await _click(arena, arena.get("_page_next"))
	_check(arena.get("_roster_page") == 1, "mouse opens the next page")
	await _key(KEY_Z)
	_check((arena.get("party") as Array).back() == expected_second[0], "keyboard adds a new character to the party")
	await _click(arena, rows[9]["up"])
	_check((arena.get("party") as Array)[4] == expected_second[0], "reorder works on the second page")
	await _mouse(arena, TEAM_PANEL.get_center(), MOUSE_BUTTON_WHEEL_UP)
	_check(arena.get("_roster_page") == 0 and _visible_ids(arena) == expected_first, "wheel over roster returns to page 1")
	_check((arena.get("party") as Array)[4] == expected_second[0], "new character stays selected off-page")
	await _mouse(arena, TEAM_PANEL.get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	var second_party: Array = (arena.get("party") as Array).duplicate()
	await _click(arena, arena.get("_start"))
	await _frames(3)
	var battle_screen: Control = main.get("current")
	var battle: BattleState = battle_screen.get("state")
	_check(battle != null and (battle_screen.get("party_ids") as Array) == second_party, "actual battle receives the complete cross-page team")
	main.call("show_arena")
	await _frames(3)
	arena = main.get("current")
	_check(arena.get("_roster_page") == 1 and (arena.get("party") as Array) == second_party, "returning to Arena restores roster page and team")
	main.queue_free()
	await _frames(2)
	print("ARENA ROSTER: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
