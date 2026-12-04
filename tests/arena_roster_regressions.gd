extends SceneTree
## Godot --headless --path . --script res://tests/arena_roster_regressions.gd
const MAIN := preload("res://scenes/boot/main.tscn")
const NEW_MOVES := {"kratos":["leviathan_cleave","frost_throw","spartan_shield_bash","blades_of_chaos_cyclone"],"aerith_gainsborough":["tempest_orb","arcane_ward","healing_wind","great_gospel"],"goku":["meteor_rush","ki_blast_volley","instant_transmission_strike","kamehameha"],"loki":["illusion_daggers","mirror_ambush","arcane_scepter_blast","jotun_mischief_storm"],"boba_fett":["ee3_burst","wrist_flamethrower","jetpack_missile","seismic_charge"],"darth_vader":["saber_throw","force_choke","imperial_cleave","sith_storm"],"dio_brando":["knife_barrage","space_ripper","muda_barrage","za_warudo_road_roller"],"hulk":["thunderclap","boulder_hurl","gamma_charge","worldbreaker_smash"],"gojo_satoru":["lapse_blue","reversal_red","hollow_purple","unlimited_void"]}
const TEAM_PANEL := Rect2(10, 42, 250, 286)
const BAT_VARIANTS := ["batman_arkham", "batman_batmobile"]
const ALTERNATE_LOOKS := ["miles_morales", "spider_man_2099", "gojo_awakened"]
const ATLAS_HASHES := {
	"gojo_awakened.png": "de82ffeba8aec98244604b9a31b32c72466255ef9a26308005c679fc63b628d9",
	"gojo_honored_one.png": "7cbf3a24895cae42d0d3690d0ef7ea52cf090ee0a43877feb78aeb633196bf1a",
	"spider_man_2099_sheet_384x256.png": "1dfb905604840baaa16a22603a84b53cec2d278ec67d68e1b9297bbe2f2a739f",
	"spider_man_miles_morales_sheet_384x256.png": "5d8ec88d733475aaa1b03605d42e41e678b79b16232f8b1a0469d9642067c175",
}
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



func _verify_batman_variants(content: ContentDB) -> void:
	var original := content.get_character("batman")
	var arkham := content.get_character("batman_arkham")
	var mobile := content.get_character("batman_batmobile")
	_check(original != null and arkham != null and mobile != null, "all three independent Batman records load")
	if original == null or arkham == null or mobile == null:
		return
	_check(original.name == "Batman" and original.sheet == "res://assets/battle/sheets/batman.png" and original.sheet_transform == "res://assets/battle/sheets/batman_armoured.png", "original Batman remains on his original art paths")
	_check(Array(original.moves) == ["punch", "batarang", "dark_knight", "grapple_kick"], "original Batman retains the original moves")
	_check(arkham.name == "Arkham Batman" and mobile.name == "Batman (Batmobile)", "Arena variants have the correct distinct labels")
	_check(Array(arkham.moves) == Array(original.moves), "Arkham keeps the four old kits' move IDs and stats")
	_check(Array(mobile.moves) == ["batmobile_pursuit_ram", "batmobile_vulcan_barrage", "batmobile_emp_shockwave", "batmobile_self_destruction"], "Batmobile dispatch uses exactly its four declared IDs")
	_check(arkham.sheet != original.sheet and arkham.sheet_transform != original.sheet_transform and arkham.sheet == mobile.sheet and arkham.sheet_transform == mobile.sheet_transform, "both variants share a distinct base/armour pair without touching original Batman art")
	for path in [arkham.sheet, arkham.sheet_transform]:
		_check(FighterSprite.check_sheet(load(path) as Texture2D) == "", "shared Batman art loads: %s" % path)
	var wild_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	for area: Dictionary in wild_data["areas"].values():
		for entry: Dictionary in area["pool"]:
			_check(str(entry["id"]) not in BAT_VARIANTS, "neither variant is in a Story catch pool")
	_check("batman_arkham" not in Story.STARTERS and "batman_batmobile" not in Story.STARTERS, "neither variant is a Story starter")
	_check(wild_data["areas"]["north_meadow"]["pool"].any(func(entry: Dictionary) -> bool: return str(entry["id"]) == "batman"), "original Batman remains in Story")
	for id: String in BAT_VARIANTS:
		var record := content.get_character(id)
		_check(Progression.moves_at(record, 1).size() == 2 and Progression.moves_at(record, 12).size() == 4, "%s unlocks his full kit by level 12" % id)
		var made := BattleEngine.create_battle(content, [id], "first_fight", {"specials": ["transform"], "levels": {id: 12}})
		var state := made["state"] as BattleState
		_check(state != null and BattleEngine.check_action(state, {"kind": "transform"}) == "", "%s can enter and transform in Arena" % id)
		if state == null:
			continue
		var transform_events := BattleEngine.take_turn(state, {"kind": "transform"})
		_check(state.fighter(0).transformed and transform_events.any(func(e: Dictionary) -> bool: return e["type"] == "transform"), "%s emits a real transform event" % id)
		if id != "batman_batmobile":
			continue
		var signature := content.get_move("batmobile_self_destruction")
		_check(signature.pp == 1 and signature.power <= 75 and signature.description.contains("only PP"), "Overload is capped and explicitly spends its only PP before restoration")
		var opponent := state.fighter(1)
		opponent.hp = 600
		opponent.max_hp = 600
		var actor := state.fighter(0)
		var actor_hp := actor.hp
		var use_signature := {"kind": "move", "move": signature.id}
		var fight_events := BattleEngine.take_turn(state, use_signature)
		var enemy_damage := 0
		for e: Dictionary in fight_events:
			if str(e.get("uid", "")) == actor.uid and str(e.get("type", "")) in ["damage", "counter"]:
				enemy_damage += int(e.get("hp_lost", 0))
		_check(opponent.hp < 600 and opponent.alive() and actor.alive() and state.phase == "choose" and state.result.is_empty(), "Overload does normal nonterminal combat damage against a healthy foe")
		_check(actor_hp - actor.hp == enemy_damage, "Overload adds no unlogged self-damage or recoil")
		_check(int(actor.pp[signature.id]) == 0 and BattleEngine.check_action(state, use_signature).contains("no uses left"), "the signature consumes its only PP and cannot immediately repeat")


func _third_arena_page(main: Control, arena: Control) -> void:
	var rows: Array = arena.get("_rows")
	var baseline_party: Array = (arena.get("party") as Array).duplicate()
	await _key(KEY_PAGEUP)
	await _click(arena, rows[0]["main"])
	await _click(arena, rows[1]["main"])
	_check((arena.get("party") as Array).size() == baseline_party.size() - 2, "two team slots are freed for both variants")
	await _key(KEY_PAGEDOWN)
	await _click(arena, arena.get("_page_next"))
	_check(arena.get("_roster_page") == 2 and _visible_ids(arena) == BAT_VARIANTS + ALTERNATE_LOOKS, "page 3 shows the two Batman variants and the three alternate looks")
	_check((arena.get("_page_label") as Label).text == "Page 3 / 3" and (arena.get("_page_next") as Button).disabled, "last-page label and boundaries are correct")
	_check_layout(arena)
	var focus := root.gui_get_focus_owner() as Button
	_check(focus != null and str(focus.get_meta("id", "")) == BAT_VARIANTS[0], "page 3 focuses Arkham Batman")
	await _key(KEY_PAGEDOWN)
	_check(arena.get("_roster_page") == 2, "cannot page past the alternate looks")
	for i in range(18, rows.size()):
		var row_btn: Button = rows[i]["main"]
		var shown := (main.get("content") as ContentDB).get_character(str(rows[i]["id"])).name
		var width := GauntletUI.font().get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		_check(width <= row_btn.size.x - 81.0, "%s fits its roster row at the actual game font size" % shown)
		if str(rows[i]["id"]) in BAT_VARIANTS:
			await _click(arena, row_btn)
	for id: String in ALTERNATE_LOOKS:
		var row_btn: Button = rows[ContentDB.ROSTER.find(id)]["main"]
		row_btn.grab_focus()
		await _frames(1)
		var preview := arena.get("_sprite") as FighterSprite
		var preview_atlas := preview.texture as AtlasTexture
		var desc := arena.get("_char_desc") as Label
		_check(preview_atlas.atlas.resource_path == (main.get("content") as ContentDB).get_character(id).sheet and desc.text.begins_with("Arena only."), "%s has the correct preview and scope copy on page 3" % id)
	var combined_team: Array = (arena.get("party") as Array).duplicate()
	_check(combined_team.slice(combined_team.size() - 2) == BAT_VARIANTS, "both distinct variants are selectable on page 3")
	var roster_image_path := OS.get_environment("HUMANMON_BATMAN_ARENA_SCREENSHOT")
	if DisplayServer.get_name() != "headless" and not roster_image_path.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(roster_image_path)
	await _click(arena, arena.get("_start"))
	await _frames(3)
	var screen: Control = main.get("current")
	_check((screen.get("party_ids") as Array) == combined_team, "real Arena battle receives both variants in order")
	main.call("show_arena")
	await _frames(3)
	var reopened: Control = main.get("current")
	_check(reopened.get("_roster_page") == 2 and (reopened.get("party") as Array) == combined_team, "returning from battle restores the third page and its team")


func _verify_alternate_looks(main: Control) -> void:
	var content: ContentDB = main.get("content")
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	for id: String in ALTERNATE_LOOKS:
		var d := content.get_character(id)
		if d == null:
			_check(false, "%s loads as a separate Arena record" % id)
			continue
		var canonical_id := "gojo_satoru" if id == "gojo_awakened" else "spider_man"
		var original := content.get_character(canonical_id)
		_check(d.sheet != original.sheet and Array(d.moves) == Array(original.moves) and d.move_levels == original.move_levels, "%s keeps the exact established move/level kit without replacing its original sheet" % id)
		_check(id not in Story.STARTERS and not wild["areas"].values().any(func(area: Dictionary) -> bool: return area["pool"].any(func(entry: Dictionary) -> bool: return str(entry["id"]) == id)), "%s is absent from every Story starter and catch list" % id)
		for path: String in [d.sheet, d.sheet_transform]:
			if path.is_empty():
				continue
			_check(ATLAS_HASHES.has(path.get_file()) and FileAccess.get_sha256(path) == ATLAS_HASHES.get(path.get_file()), "%s is an exact original atlas" % path)
		var profile: Dictionary = main.get("progress")
		profile["flags"]["transform_unlocked"] = true
		main.call("start_battle", [id], "first_fight")
		await _frames(3)
		var screen: Control = main.get("current")
		var state := screen.get("state") as BattleState
		var actor := state.fighter(0)
		var sprites: Array = screen.get("_sprite")
		var tex := sprites[0]["tex"] as FighterSprite
		var s := tex.texture as AtlasTexture
		_check(s.atlas.resource_path == d.sheet, "%s dispatches its real battle base asset" % id)
		for mid: String in d.moves:
			screen.call("_play_move_animation", 0, actor.uid, mid)
			s = tex.texture as AtlasTexture
			_check(s.atlas.resource_path == d.sheet and tex.anim == "attack" and s.region.position.y == s.region.size.y, "%s / %s uses the variant's own stock attack row, not a canonical move clip" % [id, mid])
		var action := {"kind": "transform"}
		if id == "gojo_awakened":
			_check(d.transform_name == "Honored One" and BattleEngine.check_action(state, action).is_empty(), "Awakened Gojo has the real Honored One transformation")
			var events := BattleEngine.take_turn(state, action)
			var found := false
			for e: Dictionary in events:
				if e["type"] == "transform":
					found = true
					screen.call("_show_transform", e)
					break
			_check(found and actor.transformed, "Awakened Gojo produces a battle transform event")
			await create_timer(0.25).timeout
			s = tex.texture as AtlasTexture
			_check(s.atlas.resource_path == d.sheet_transform and d.sheet_transform != original.sheet_transform, "transformation dispatches the authored Honored One atlas")
			screen.call("_play_move_animation", 0, actor.uid, d.moves[0])
			s = tex.texture as AtlasTexture
			_check(s.atlas.resource_path == d.sheet_transform and s.region.position.y == s.region.size.y, "transformed Gojo uses the stock Honored One attack row")
		else:
			_check(d.sheet_transform.is_empty() and d.transform_name.is_empty() and BattleEngine.check_action(state, action).contains("can't transform."), "%s cannot transform even with the global Arena switch on" % id)


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var main: Control = MAIN.instantiate()
	main.set("save_path", "user://arena_roster_regression_%d.json" % Time.get_ticks_usec())
	root.add_child(main)
	await _frames(3)
	var content: ContentDB = main.get("content")
	_validation(content)
	_verify_batman_variants(content)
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
	await _third_arena_page(main, arena)
	await _verify_alternate_looks(main)
	main.queue_free()
	await _frames(2)
	print("ARENA ROSTER: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
