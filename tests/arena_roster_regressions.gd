extends SceneTree
## Godot --headless --path . --script res://tests/arena_roster_regressions.gd
const MAIN := preload("res://scenes/boot/main.tscn")
const NEW_MOVES := {"kratos":["leviathan_cleave","frost_throw","spartan_shield_bash","blades_of_chaos_cyclone"],"aerith_gainsborough":["tempest_orb","arcane_ward","healing_wind","great_gospel"],"goku":["meteor_rush","ki_blast_volley","instant_transmission_strike","kamehameha"],"loki":["illusion_daggers","mirror_ambush","arcane_scepter_blast","jotun_mischief_storm"],"boba_fett":["ee3_burst","wrist_flamethrower","jetpack_missile","seismic_charge"],"darth_vader":["saber_throw","force_choke","imperial_cleave","sith_storm"],"dio_brando":["knife_barrage","space_ripper","muda_barrage","za_warudo_road_roller"],"hulk":["thunderclap","boulder_hurl","gamma_charge","worldbreaker_smash"],"gojo_satoru":["lapse_blue","reversal_red","hollow_purple","unlimited_void"]}
const TEAM_PANEL := Rect2(10, 42, 250, 286)
const BAT_VARIANTS := ["batman_arkham"]
const VEHICLE_EXACT := ["batmobile_pursuit_ram", "batmobile_vulcan_barrage", "batmobile_emp_shockwave", "batmobile_self_destruction"]
const ALTERNATE_LOOKS := ["miles_morales", "spider_man_2099"]
const ARENA_GUESTS := ["joker", "superman"]
## Hashes of the two Spider-Man alternate sheets as they are now (updated 2026-12-20 after the white edge cleanup
## changed 15 and 22 edge pixels in them). A change to either sheet should be on purpose.
const ATLAS_HASHES := {
	"spider_man_2099_sheet_384x256.png": "409bad2502d6facc5550f9874381c64e5a0b1e01f72d74a8acb1c35ad1f086ec",
	"spider_man_miles_morales_sheet_384x256.png": "09160893206bf179466b1996538159588c3137c47db78deb42d4a1db3e526ab3",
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
		# the pack's four moves, in order, plus the two new normal moves (data/moves/hero_new_moves.json)
		var added: Array = content.hero_new_moves.get(id, []).map(func(row): return str(row[0]))
		_check(Array(d.moves).filter(func(m): return not added.has(m)) == NEW_MOVES[id], "%s has the exact pack move IDs" % id)
		_check(Progression.moves_at(d, 1).size() == 2 and Progression.moves_at(d, 12).size() == 4 + added.size(), "%s unlocks two moves at level 1 and its whole kit at level 12" % id)
		_check(not meadow.any(func(entry: Dictionary) -> bool: return str(entry["id"]) == id), "%s is not added to the early Story pool" % id)
		for sheet in [d.sheet, d.sheet_transform]:
			var tex := load(str(sheet)) as Texture2D
			_check(FighterSprite.check_sheet(tex) == "", "%s has a usable base/form sheet" % id)
		var result := BattleEngine.create_battle(content, [id], "first_fight", {"specials": ["transform"], "levels": {id: 12}})
		var battle: BattleState = result["state"]
		_check(battle != null and BattleEngine.check_action(battle, {"kind": "transform"}) == "", "%s enters Arena and can transform when enabled" % id)
		if battle != null:
			var defs := BattleEngine.move_options(battle)
			_check(defs.size() + battle.fighter(0).arts.size() == Progression.MOVE_SLOTS, "%s fights with four moves at level 12 (the four-move rule)" % id)
			BattleEngine.take_turn(battle, {"kind": "transform"})
			_check(battle.fighter(0).transformed, "%s actually transforms" % id)



func _verify_batman_variants(content: ContentDB) -> void:
	var original := content.get_character("batman")
	var arkham := content.get_character("batman_arkham")
	_check(original != null and arkham != null and not content.characters.has("batman_batmobile"), "regular Batman and Arkham are the only Batman fighters")
	_check(Array(arkham.moves) == Array(original.moves) and original.special_moves.is_empty(), "both retain the original kit and only Arkham gains the vehicle")
	_check(Array(arkham.special_moves) == VEHICLE_EXACT and Array(arkham.special_move_levels) == [1, 1, 5, 12], "vehicle keeps its four original moves and level gates")
	_check(BattleEngine.create_battle(content, ["batman_batmobile"], "first_fight")["state"] == null, "vehicle cannot start a battle as a fighter")
	var low := BattleEngine.create_battle(content, ["batman_arkham"], "first_fight", {"levels":{"batman_arkham":1}})["state"] as BattleState
	var opts := BattleEngine.special_move_options(low)
	_check(opts.size() == 4 and opts[0]["enabled"] and opts[1]["enabled"] and not opts[2]["enabled"] and not opts[3]["enabled"], "two vehicle attacks are available at level 1")
	_check(not BattleEngine.check_action(low, {"kind":"move","move":VEHICLE_EXACT[0]}).is_empty() and not BattleEngine.check_action(low, {"kind":"special_move","move":"batarang"}).is_empty(), "ordinary and special attacks cannot be invoked through the wrong menu")
	for mid: String in low.fighter(0).moves:
		low.fighter(0).pp[mid] = 0
	_check(BattleEngine.move_options(low)[0]["move"].id == MoveDef.WILD_SWING, "normal moves alone determine Wild Swing fallback")
	var high := BattleEngine.create_battle(content, ["batman_arkham"], "first_fight", {"levels":{"batman_arkham":12},"moves":{"batman_arkham":["punch"]},"bag":{"ether":1}})["state"] as BattleState
	var f := high.fighter(0)
	var foe := high.fighter(1)
	foe.hp = 600
	foe.max_hp = 600
	var hp_before := f.hp
	var regular_pp := int(f.pp["punch"])
	var mid: String = VEHICLE_EXACT[-1]
	var use := {"kind":"special_move","move":mid}
	var events := BattleEngine.take_turn(high, use)
	var incoming := 0
	for e: Dictionary in events:
		if str(e.get("uid", "")) == f.uid and e["type"] == "damage":
			incoming += int(e.get("hp_lost", 0))
	_check(events.any(func(e: Dictionary) -> bool: return e["type"] == "move" and e.get("move") == mid and e.get("uid") == f.uid), "animation event is an attack by Arkham")
	_check(foe.hp < 600 and foe.alive() and high.result.is_empty() and f.hp == hp_before - incoming and f.def == arkham and not f.transformed, "Overload deals normal damage, no recoil or persistent swap")
	_check(int(f.pp[mid]) == 0 and int(f.pp["punch"]) == regular_pp and BattleEngine.check_action(high, use).contains("no uses left"), "Overload uses only its single PP")
	var ether := {"kind":"item","item":"ether","target":0,"move":mid}
	BattleEngine.take_turn(high, ether)
	_check(int(f.pp[mid]) == 1 and int(high.bag.get("ether",0)) == 0, "Ether restores that vehicle move")
	_check(f.clone().special_moves == f.special_moves, "cloned battles retain unlocked vehicle moves")


func _third_arena_page(main: Control, arena: Control) -> void:
	var rows: Array = arena.get("_rows")
	var baseline_party: Array = (arena.get("party") as Array).duplicate()
	await _key(KEY_PAGEUP)
	await _click(arena, rows[0]["main"])
	_check((arena.get("party") as Array).size() == baseline_party.size() - 1, "a slot is freed for Arkham")
	await _key(KEY_PAGEDOWN)
	await _click(arena, arena.get("_page_next"))
	_check(arena.get("_roster_page") == 2 and _visible_ids(arena) == ContentDB.ROSTER.slice(18, 27), "page 3 keeps earlier variants and adds four Shinobi")
	_check((arena.get("_page_label") as Label).text == "Page 3 / 8" and not (arena.get("_page_next") as Button).disabled, "page 3 can advance to the remaining Shinobi")
	_check_layout(arena)
	var focus := root.gui_get_focus_owner() as Button
	_check(focus != null and str(focus.get_meta("id", "")) == BAT_VARIANTS[0], "page 3 focuses Arkham Batman")
	await _key(KEY_PAGEDOWN)
	_check(arena.get("_roster_page") == 3 and _visible_ids(arena) == ContentDB.ROSTER.slice(27, 36) and not (arena.get("_page_next") as Button).disabled, "page 4 shows the last four Shinobi and the first new heroes")
	await _key(KEY_PAGEDOWN)
	_check(arena.get("_roster_page") == 4 and _visible_ids(arena) == ContentDB.ROSTER.slice(36, 45) and not (arena.get("_page_next") as Button).disabled, "page 5 shows more new heroes and goes on")
	for _i in 3:
		await _key(KEY_PAGEDOWN)
	_check(arena.get("_roster_page") == 7 and _visible_ids(arena) == ContentDB.ROSTER.slice(63, 72) and (arena.get("_page_next") as Button).disabled, "page 8 shows the last new heroes and stops at the end")
	for _i in 5:
		await _key(KEY_PAGEUP)
	for i in range(18, rows.size()):
		var row_btn: Button = rows[i]["main"]
		var shown := (main.get("content") as ContentDB).get_character(str(rows[i]["id"])).name
		var width := GauntletUI.font().get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		_check(width <= row_btn.size.x - 81.0, "%s fits its roster row at the actual game font size" % shown)
		if str(rows[i]["id"]) in BAT_VARIANTS:
			await _click(arena, row_btn)
	for id: String in ALTERNATE_LOOKS + ARENA_GUESTS:
		var row_btn: Button = rows[ContentDB.ROSTER.find(id)]["main"]
		row_btn.grab_focus()
		await _frames(1)
		var preview := arena.get("_sprite") as FighterSprite
		var preview_atlas := preview.texture as AtlasTexture
		var desc := arena.get("_char_desc") as Label
		_check(preview_atlas.atlas.resource_path == (main.get("content") as ContentDB).get_character(id).sheet and desc.text.begins_with("Arena only."), "%s has the correct preview and scope copy on page 3" % id)
	var combined_team: Array = (arena.get("party") as Array).duplicate()
	_check(combined_team.slice(combined_team.size() - 1) == BAT_VARIANTS, "Arkham is selectable on page 3")
	var roster_image_path := OS.get_environment("HUMANMON_BATMAN_ARENA_SCREENSHOT")
	if DisplayServer.get_name() != "headless" and not roster_image_path.is_empty():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(roster_image_path)
	await _click(arena, arena.get("_start"))
	await _frames(3)
	var screen: Control = main.get("current")
	_check((screen.get("party_ids") as Array) == combined_team, "real Arena battle receives Arkham in order")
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
		var canonical_id := "spider_man"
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
		_check(d.sheet_transform.is_empty() and d.transform_name.is_empty() and BattleEngine.check_action(state, action).contains("can't transform."), "%s cannot transform even with the global Arena switch on" % id)


func _verify_awakened(main: Control) -> void:
	var content: ContentDB = main.get("content")
	var d := content.get_character("gojo_satoru")
	_check(not content.characters.has("gojo_awakened") and not ContentDB.ROSTER.has("gojo_awakened"), "Awakened Gojo is not a selectable fighter")
	_check(d.name == "Satoru Gojo" and d.transform_name == "Awakened Gojo" and d.sheet_transform == "res://assets/battle/sheets/gojo_six_eyes.png", "Satoru owns the authored awakened form")
	main.call("start_battle", ["gojo_satoru"], "first_fight")
	await _frames(3)
	var screen := main.get("current") as Control
	var state := screen.get("state") as BattleState
	var s := (screen.get("_sprite") as Array)[0]["tex"] as FighterSprite
	_check((s.get("_atlas") as AtlasTexture).atlas.resource_path == d.sheet, "Gojo starts on the regular authored sheet")
	var events := BattleEngine.take_turn(state, {"kind":"transform"})
	var found := false
	for e: Dictionary in events:
		if e["type"] == "transform":
			found = str(e["form"]) == "Awakened Gojo"
			var form_swap := screen.call("_show_transform", e) as Tween
			if form_swap != null and form_swap.is_running():
				await form_swap.finished
			break
	_check(found and state.fighter(0).transformed and (s.get("_atlas") as AtlasTexture).atlas.resource_path == d.sheet_transform, "Gojo really loads the authored Awakened sheet")


func _finish_dialogue(screen: Control) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		var mode := str(screen.get("mode"))
		if mode == "main":
			return
		if mode != "message":
			_check(false, "dialogue advanced into an unexpected command menu: %s" % mode)
			return
		# Let routine messages advance on their own. A queued confirm at the
		# end of one can reach FIGHT after the command plate is back.
		if screen.get("_waiting") and float(screen.get("_auto_advance_left")) < 0.0:
			await _key(KEY_Z)
		else:
			await process_frame
	_check(false, "battle dialogue did not return to the command plate")


func _verify_batmobile_menu(main: Control) -> void:
	(main.get("settings") as Dictionary)["text_speed"] = "instant"
	var profile := main.get("progress") as Dictionary
	profile["humanmons"]["batman_arkham"]["level"] = 12
	main.call("start_battle", ["batman_arkham"], "first_fight")
	await _frames(3)
	var screen: Control = main.get("current")
	await _finish_dialogue(screen)
	_check(screen.get("mode") == "main", "real Arkham fight reaches the main command plate")
	var state := screen.get("state") as BattleState
	var actor := state.fighter(0)
	var menu := screen.get("_menu_area") as Control
	screen.call("_show_special")
	var mobile := menu.get_children().filter(func(b: Button) -> bool: return b.get_meta("special_id", "") == "batmobile")
	_check(mobile.size() == 1 and not mobile[0].disabled, "Special has a separate Batmobile entry")
	if mobile.is_empty():
		return
	await _click(screen, mobile[0])
	var cards := menu.get_children().filter(func(b: Button) -> bool: return b.has_meta("move_id"))
	_check(screen.get("mode") == "batmobile" and cards.size() == 4, "real submenu shows four deploy choices")
	for b: Button in cards:
		_check(Rect2(10, 287, 360, 65).encloses(Rect2(b.position, b.size)), "Batmobile option stays within the plate")
	await _key(KEY_ESCAPE)
	var focus := root.gui_get_focus_owner() as Button
	_check(screen.get("mode") == "special" and focus.get_meta("special_id", "") == "batmobile", "Escape restores focus to the Batmobile entry")
	await _key(KEY_Z)
	_check(screen.get("mode") == "batmobile", "keyboard opens the deploy menu")
	var first := root.gui_get_focus_owner() as Button
	var id: String = first.get_meta("move_id", "")
	_check(id == "batmobile_pursuit_ram", "keyboard starts on Pursuit Ram")
	var before := int(actor.pp.get(id, 0))
	var before_pp := actor.pp.duplicate()
	state.fighter(1).hp = 600
	state.fighter(1).max_hp = 600
	await _key(KEY_Z)
	await _finish_dialogue(screen)
	var sprite := (screen.get("_sprite") as Array)[0]["tex"] as FighterSprite
	_check(int(actor.pp.get(id, 0)) == before - 1 and screen.get("mode") == "main", "keyboard attack consumes PP and returns to commands")
	_check(actor.moves.all(func(mid: String) -> bool: return actor.pp[mid] == before_pp[mid]), "dialogue confirm never spends a regular move")
	var idle_deadline := Time.get_ticks_msec() + 2500
	while sprite.anim != "idle" and Time.get_ticks_msec() < idle_deadline:
		await process_frame
	_check(sprite.anim == "idle" and sprite.texture is AtlasTexture and (sprite.texture as AtlasTexture).atlas.resource_path == actor.def.sheet, "Arkham uses the Batman sprite after vehicle and foe animations finish")
	state.bag["ether"] = 1
	screen.call("_show_item_target", "ether")
	_check(screen.get("mode") == "item_move_type", "Ether keeps the two groups separate in the actual UI")
	focus = root.gui_get_focus_owner() as Button
	_check(focus != null and focus.get_meta("refill_type", "") == "BATMOBILE", "Ether focuses the only group with missing PP")
	await _key(KEY_Z)
	_check(menu.get_children().any(func(b: Button) -> bool: return b.get_meta("label", "") == "Pursuit Ram" and not b.disabled), "actual Ether UI shows the spent Special move")
	for b: Button in menu.get_children():
		if b.get_meta("label", "") != "":
			_check(Rect2(10, 287, 360, 65).encloses(Rect2(b.position, b.size)), "Batmobile refill layout stays on the plate: %s (%s, %s)" % [b.get_meta("label"), b.position, b.size])

	await _key(KEY_Z)
	await _finish_dialogue(screen)
	_check(actor.pp == before_pp and state.bag.get("ether", 0) == 0, "keyboard Ether restores spent Pursuit Ram PP and consumes one item")


func _verify_guest_fighters(content: ContentDB) -> void:
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	for id: String in ARENA_GUESTS:
		var d := content.get_character(id)
		_check(d != null and d.sheet == "res://assets/battle/sheets/%s.png" % id and d.sheet_transform.is_empty(), "%s has only his supplied base sheet" % id)
		_check(FighterSprite.check_sheet(load(d.sheet) as Texture2D).is_empty(), "%s has a real 6x4 fighter atlas" % id)
		_check(id not in Story.STARTERS and not wild["areas"].values().any(func(area: Dictionary) -> bool: return area["pool"].any(func(entry: Dictionary) -> bool: return str(entry["id"]) == id)), "%s is Arena only" % id)
		_check(d.preview_only and d.moves.is_empty() and d.special_moves.is_empty(), "%s has only a model preview until the attacks are ready" % id)
		var made := BattleEngine.create_battle(content, [id], "first_fight")
		_check(made["state"] == null and not made["errors"].is_empty(), "%s cannot enter a battle without completed moves" % id)


func _verify_arena_start_level(main: Control) -> void:
	main.call("show_arena")
	await process_frame
	var arena: Control = main.get("current")
	var level: Button = arena.get("_level_choice")
	var profile: Dictionary = main.get("progress")
	_check(arena.get("_start_level") == 10 and level.text.contains("Lv 10"), "a fresh Arena defaults to level 10")
	level.grab_focus()
	for want in [20, 30, 1, 5, 10]:
		await _key(KEY_RIGHT)
		_check(arena.get("_start_level") == want and level.has_focus(), "Right selects Lv %d without moving focus" % want)
	await _key(KEY_LEFT)
	_check(arena.get("_start_level") == 5, "Left selects level 5")
	arena.set("party", ["gaara"])
	(arena.get("_start") as Button).pressed.emit()
	await process_frame
	var state: BattleState = (main.get("current") as Control).get("state")
	_check(state.fighter(0).level == 5 and state.fighter(1).level == 5, "the selected level reaches both sides of an actual Arena battle")
	var gains := Progression.give_xp_events(profile.duplicate(true), main.get("content"), ["gaara"], Progression.xp_to_next(5))
	_check(gains[1]["from_level"] == 5 and gains[1]["to_level"] == 6, "Arena XP starts at the selected floor")
	profile.erase("arena_start_level")
	main.call("show_arena")
	await process_frame
	arena = main.get("current")
	_check(arena.get("_start_level") == 5 and not profile.has("arena_start_level"), "the Arena reloads its setting without changing progress")
	var reset: Button = arena.get("_reset")
	reset.pressed.emit()
	_check(arena.get("_start_level") == 5, "first reset press asks for confirmation")
	reset.pressed.emit()
	profile = main.get("progress")
	_check(arena.get("_start_level") == 1 and Progression.level_of(profile, "iron_man") == 1, "confirmed reset clears XP and returns to Lv 1")
	_check(Progression.battle_options({"humanmons": {"iron_man": {"level": 3}}}, ["iron_man"])["levels"]["iron_man"] == 3, "Story still uses its own levels")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var main: Control = MAIN.instantiate()
	main.set("save_path", "user://arena_roster_regression_%d.json" % Time.get_ticks_usec())
	root.add_child(main)
	await _frames(3)
	var content: ContentDB = main.get("content")
	if not content.is_valid():
		_check(false, "content loads: %s" % ", ".join(content.errors))
		quit(1)
		return
	_validation(content)
	_verify_batman_variants(content)
	_verify_guest_fighters(content)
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
	await _verify_awakened(main)
	await _verify_batmobile_menu(main)
	await _verify_arena_start_level(main)
	main.queue_free()
	await _frames(2)
	print("ARENA ROSTER: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
