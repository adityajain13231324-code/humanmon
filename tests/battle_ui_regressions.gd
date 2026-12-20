extends SceneTree
## Focused battle UI regressions. Run with --headless --script res://tests/battle_ui_regressions.gd.

const BATTLE := preload("res://scenes/battle/battle.tscn")

class FixtureMain extends Node:
	var content := ContentDB.load_default()
	var progress := {"story": {}}
	var settings := {"battle_theme": "classic", "text_speed": "instant", "reduced_motion": true}

var _count := 0
var _fail := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	_count += 1
	if not ok:
		_fail += 1
		push_error(description)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await process_frame
	await _frames(2)


func _mouse(b: Control, btn: MouseButton, p: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = btn
		e.position = root.get_final_transform() * b.get_global_transform_with_canvas() * p
		e.global_position = e.position
		e.pressed = pressed
		Input.parse_input_event(e)
		await process_frame
	await _frames(2)


func _button(b: Control, caption: String) -> Button:
	for child in (b.get("_menu_area") as Control).get_children():
		if child is Button and child.text == caption:
			return child
	return null


func _click(b: Control, caption: String) -> void:
	var button := _button(b, caption)
	_check(button != null, "%s is visible in %s" % [caption, b.get("mode")])
	if button != null:
		await _mouse(b, MOUSE_BUTTON_LEFT, button.position + button.size * 0.5)


func _advance_to_commands(b: Control) -> void:
	for i in range(12):
		if b.get("mode") == "main":
			return
		# Use the same callback as a real left-click without depending on window
		# focus in headless mode. Deferred frames separate successive messages.
		b.call("_do_advance")
		await _frames(2)


func _run() -> void:
	var content := ContentDB.load_default()
	var normal: BattleState = BattleEngine.create_battle(content, ["iron_man"], "first_fight")["state"]
	# Overkill: the blot has less HP left than the Laser deals, so the text must use the HP really lost.
	normal.fighter(1).hp = 10
	var foe_hp := normal.fighter(1).hp
	var raw := int(BattleEngine.damage_against(content, normal.fighter(0), "laser", normal.fighter(1))["damage"])
	var events := BattleEngine.take_turn(normal, {"kind": "move", "move": "laser"})
	var found := false
	for e: Dictionary in events:
		if e.get("type") != "damage":
			continue
		found = true
		_check(int(e["amount"]) == raw and raw > foe_hp, "Laser's raw damage (%d) is more than the blot has left" % raw)
		_check(int(e["hp_lost"]) == foe_hp, "Laser removes the 10 HP Smudge Blot had left")
		_check(str(e["text"]).contains("took 10 damage"), "Laser dialogue matches effective HP loss")
		break
	_check(found, "Laser generated a damage event")
	for fixture: Dictionary in [
		{"id": "first_fight", "options": {}, "text": "Smudge Blot appears!"},
		{"id": "first_fight", "options": {"wild": "spider_man"}, "text": "A wild Spider-Man appears!"},
		{"id": BattleEngine.TRAINING_ENCOUNTER, "options": {"training": true}, "text": "Training: every move is unlocked."},
		{"id": BattleEngine.ROUTE1_SPAR, "options": {}, "text": "Goku wants to test you!"},
		{"id": "route1_mara", "options": {}, "text": "Mara sends out Captain America!"},
		{"id": "boss", "options": {}, "text": "The Ink Warden rises to fight!"},
		{"id": "pedestal_kratos", "options": {"trust": true}, "text": "Kratos wants to test you!"},
		{"id": "trust_spider_man", "options": {"trust": true}, "text": "Spider-Man wants to test you!"},
	]:
		var started := BattleEngine.create_battle(content, ["iron_man"], fixture["id"], fixture["options"])
		var intro: Array = started["events"]
		var opponent := intro.filter(func(e: Dictionary) -> bool: return e["type"] == "send_out" and e["side"] == 1)
		_check(opponent.size() == 1 and str(opponent[0]["text"]).begins_with(fixture["text"]), "one context-specific opponent intro: %s" % fixture["text"])
		_check(intro.size() == 2 and intro[-1]["side"] == 0, "the player's send-out follows once")

	for theme in ["classic", "neon"]:
		await _exercise_theme(theme)
	await _story_battle_presentation()
	await _teamup_presentation()
	for theme in ["classic", "neon"]:
		await _special_icons(theme)

	print("BATTLE UI REGRESSIONS: %d checks, %d failures" % [_count, _fail])
	quit(0 if _fail == 0 else 1)


func _capture(name: String) -> void:
	var captures := OS.get_environment("HUMANMON_TEST_ARTIFACTS")
	if captures == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(captures.path_join(name + ".png")) == OK, "screenshot saved")


func _story_battle_presentation() -> void:
	var proxy := FixtureMain.new()
	proxy.settings["reduced_motion"] = false
	root.add_child(proxy)
	var b: Control = await _story_fixture(proxy, "route1_mara")
	await _await_line(b, "Mara would like to battle!", false)
	var intro: Control = b.get("_intro_fx")
	_check(intro != null and intro.get("trainer_tex") != null, "Mara stands on the field before her hero comes out")
	_check((b.get("_sprite")[0]["root"] as Control).modulate.a < 0.01, "your hero waits in its Stone until Go!")
	await _await_line(b, "Mara sends out Captain America!", true)
	await _capture("batch4_mara_intro")
	await _await_commands(b)
	var s: BattleState = b.get("state")
	var actor := s.fighter(0)
	var foe := s.fighter(1)
	foe.max_hp = 400
	foe.hp = 400
	var damage_fixture := b.get("_disp_hp") as Dictionary
	damage_fixture[foe.uid] = 400
	b.call("_draw_side", 1)
	b.call("_show_fight")
	var cards := (b.get("_menu_area") as Control).get_children().map(func(btn: Button): return btn.text)
	b.call("_show_special")
	_check(_button(b, "ULTIMATE") == null, "Ultimate is hidden below full charge")
	actor.ultimate_meter = 100
	b.get("_shown_ultimate")[actor.uid] = 100
	b.call("_show_special")
	var ultimate := _button(b, "ULTIMATE")
	_check(ultimate != null, "full meter shows Ultimate in Special")
	if ultimate != null:
		ultimate.grab_focus()
	await _capture("batch4_ultimate_ready")
	await _click(b, "ULTIMATE")
	await _await_line(b, "Iron Man unleashes Mega Beam!", false)
	var until := Time.get_ticks_msec() + 2500
	while (b.get("_popups") as Array).is_empty() and Time.get_ticks_msec() < until:
		await process_frame
	_check(not (b.get("_popups") as Array).is_empty() and int(damage_fixture[foe.uid]) < 400, "Ultimate plays damage and impact")
	await _capture("batch4_ultimate_attack")
	await _await_commands(b)
	b.call("_show_fight")
	_check((b.get("_menu_area") as Control).get_children().map(func(btn: Button): return btn.text) == cards, "Fight labels stay identical after Ultimate")
	var errors: Array[String] = []
	proxy.content.moves["qa_recover"] = MoveDef.from_dict({"id":"qa_recover", "name":"Recover", "stone":"neutral", "power":0,
		"pp":5, "heal":40, "description":"Recover health."}, errors, "visual fixture")
	actor.moves[0] = "qa_recover"
	actor.pp["qa_recover"] = 5
	actor.hp = actor.max_hp / 2
	actor.spd = 999
	damage_fixture[actor.uid] = actor.hp
	b.call("_draw_side", 0)
	b.call("_show_fight")
	await _click(b, "Recover")
	await _await_line(b, "Iron Man recovered health!", false)
	await create_timer(0.20).timeout
	_check(int(damage_fixture[actor.uid]) > actor.max_hp / 2, "heal event raises the displayed HP")
	await _capture("batch4_heal_fixture")
	b.queue_free()
	await process_frame
	b = await _story_fixture(proxy, "boss")
	await _await_commands(b)
	s = b.get("state")
	foe = s.fighter(1)
	foe.atk = 1
	foe.def_stat = 20
	foe.max_hp = 300
	foe.hp = 151
	s.fighter(0).atk = 40
	b.get("_disp_hp")[foe.uid] = foe.hp
	b.call("_draw_side", 1)
	b.call("_do_action", {"kind":"move", "move":"punch"})
	await _await_line(b, "The ink thickens", true)
	await _capture("batch4_warden_phase")
	await _await_line(b, "Ink Warden's Defense rose!", true)
	_check(int(b.get("_shown_stages")[foe.uid]["def"]) == 1, "Warden phase draws its Defense badge")
	await _capture("batch4_warden_defense")
	proxy.queue_free()
	await process_frame


func _special_icons(theme: String) -> void:
	var proxy := FixtureMain.new()
	proxy.settings["battle_theme"] = theme
	root.add_child(proxy)
	var b := BATTLE.instantiate() as Control
	b.set("main", proxy)
	b.set("party_ids", ["iron_man"])
	b.set("encounter_id", "first_fight")
	b.set("options", {"specials": ["scan", "ultimate", "teamup"]})
	b.set("story", true)
	proxy.add_child(b)
	await _await_commands(b)
	var state: BattleState = b.get("state")
	state.fighter(0).ultimate_meter = BattleEngine.ULTIMATE_MAX
	b.call("_show_special")
	var cards := (b.get("_menu_area") as Control).get_children().filter(func(btn: Button): return btn.has_meta("special_id"))
	_check(cards.size() == 5, "%s: all five SPECIAL cards are present" % theme)
	for card: Button in cards:
		var id := str(card.get_meta("special_id"))
		var icon: Texture2D = card.get_meta("special_icon")
		_check(icon != null and icon.get_size() == Vector2(24, 24) and icon.resource_path.ends_with("special_%s.png" % id), "%s: %s gets its native icon" % [theme, id])
		_check(card.disabled == (id in ["transform", "teamup"]), "%s: %s retains its enabled state" % [theme, id])
	await _capture("batch6_special_icons_" + theme)
	proxy.queue_free()
	await process_frame


func _teamup_presentation() -> void:
	for partner in ["captain_america", "thor"]:
		var proxy := FixtureMain.new()
		root.add_child(proxy)
		var b := BATTLE.instantiate() as Control
		b.set("main", proxy)
		b.set("party_ids", ["iron_man", partner])
		b.set("encounter_id", "first_fight")
		b.set("options", {"specials": ["scan", "ultimate", "teamup"], "bag": {"power_tonic": 1}})
		b.set("story", true)
		proxy.add_child(b)
		await _await_commands(b)
		var s: BattleState = b.get("state")
		var foe := s.fighter(1)
		foe.max_hp = 999
		foe.hp = 999
		b.get("_disp_hp")[foe.uid] = foe.hp
		b.call("_draw_side", 1)
		b.call("_show_fight")
		var cards := (b.get("_menu_area") as Control).get_children().map(func(btn: Button): return btn.text)
		b.call("_show_special")
		await _click(b, "TEAM-UP")
		_check(b.get("mode") == "teamup", "Team-Up opens the actual partner picker")
		var buttons := (b.get("_menu_area") as Control).get_children().filter(func(btn: Button): return btn.has_meta("fighter"))
		_check(buttons.size() == 1 and not buttons[0].text.contains("effective"), "partner picker reveals no effectiveness")
		buttons[0].pressed.emit()
		await _await_line(b, "Shield Ricochet Beam!" if partner == "captain_america" else "Iron Man and Thor team up!", true)
		await _capture("batch5_named_teamup" if partner == "captain_america" else "batch5_unnamed_teamup")
		await _await_line(b, "Captain America used Hero Charge!" if partner == "captain_america" else "Thor used Thunderstorm!", true)
		_check(not (b.get("_assist") as Dictionary).is_empty(), "partner is on screen for the second attack")
		await _capture("batch5_teamup_partner_" + str(partner))
		await _await_commands(b)
		_check((b.get("_assist") as Dictionary).is_empty(), "partner departs and the turn completes")
		b.call("_show_fight")
		_check((b.get("_menu_area") as Control).get_children().map(func(btn: Button): return btn.text) == cards, "ordinary Fight cards are identical after Team-Up")
		if partner == "captain_america":
			b.call("_do_action", {"kind": "item", "item": "power_tonic", "target": 0})
			await _await_line(b, "Iron Man's Attack rose!", true)
			await _capture("batch5_power_tonic")
		proxy.queue_free()
		await process_frame


func _story_fixture(proxy: FixtureMain, encounter: String) -> Control:
	var b := BATTLE.instantiate() as Control
	b.set("main", proxy)
	b.set("party_ids", ["iron_man"])
	b.set("encounter_id", encounter)
	b.set("options", {"specials": ["scan", "ultimate"]})
	b.set("story", true)
	if encounter == "boss":
		b.set("background", "sable_ink_cave")
	proxy.add_child(b)
	await process_frame
	var deadline := Time.get_ticks_msec() + 1500
	while float(b.get("_intro")) < 1.0 and Time.get_ticks_msec() < deadline:
		await process_frame
	return b


func _await_line(b: Control, text: String, advance: bool) -> void:
	var label: Label = b.get("_msg")
	var deadline := Time.get_ticks_msec() + 6000
	while not label.text.contains(text) and Time.get_ticks_msec() < deadline:
		if advance:
			b.call("_do_advance")
		await process_frame
	_check(label.text.contains(text), "playback shows " + text)


func _await_commands(b: Control) -> void:
	var deadline := Time.get_ticks_msec() + 7500
	while (b.get("_busy") or b.get("mode") != "main") and Time.get_ticks_msec() < deadline:
		b.call("_do_advance")
		await process_frame
	_check(not b.get("_busy") and b.get("mode") == "main", "battle reaches commands")


func _exercise_theme(theme: String) -> void:
	var proxy := FixtureMain.new()
	proxy.settings["battle_theme"] = theme
	root.add_child(proxy)
	var b: Control = BATTLE.instantiate()
	b.set("main", proxy)
	b.set("party_ids", ["iron_man", "thor"])
	b.set("options", {"wild": "spider_man", "specials": ["scan"], "stones": ["soul", "mind"], "bag": {"small_potion": 2}})
	b.set("story", true)
	proxy.add_child(b)
	await _frames(4)
	var msg: Label = b.get("_msg")
	var opened := msg.text
	await _mouse(b, MOUSE_BUTTON_WHEEL_DOWN, Vector2(310, 160))
	_check(msg.text == opened and bool(b.get("_waiting")), "%s: wheel does not advance dialogue" % theme)
	await _mouse(b, MOUSE_BUTTON_RIGHT, Vector2(310, 160))
	_check(msg.text == opened and bool(b.get("_waiting")), "%s: right-click does not advance dialogue" % theme)
	await _mouse(b, MOUSE_BUTTON_LEFT, Vector2(310, 160))
	_check(msg.text != opened, "%s: left-click advances dialogue" % theme)
	await _advance_to_commands(b)
	var badge_state: BattleState = b.get("state")
	var badge_cards: Array = b.get("_info")
	for bs in 2:
		badge_state.fighter(bs).status = "burn" if bs == 0 else "stun"
		b.call("_draw_side", bs)
		var nm: Label = badge_cards[bs]["name"]
		var badge: Rect2 = b.call("_badge_rect", bs)
		_check(str(badge_cards[bs]["status"]) == ("burn" if bs == 0 else "stun") and not nm.text.contains("BRN") and not nm.text.contains("STN"), "%s: side %d shows a status badge instead of text after the name" % [theme, bs])
		_check(nm.position.x + nm.size.x <= badge.position.x and badge.end.x <= (badge_cards[bs]["level"] as Label).position.x + 46.0 - 30.0 and badge.end.x <= (badge_cards[bs]["rect"] as Rect2).size.x, "%s: side %d name stays clear of the badge, badge stays on the card" % [theme, bs])
		nm.text = "Captain America Surge"
		_check(nm.clip_text and nm.position.x + nm.size.x <= badge.position.x, "%s: side %d a long name is clipped before the badge" % [theme, bs])
		badge_state.fighter(bs).status = ""
		b.call("_draw_side", bs)
		_check(str(badge_cards[bs]["status"]) == "" and is_equal_approx(nm.size.x, (badge_cards[bs]["rect"] as Rect2).size.x - 84.0), "%s: side %d badge hides and the name gets its room back" % [theme, bs])

	await _key(KEY_L)
	_check(b.get("_overlay_kind") == "log", "%s: battle log opens" % theme)
	await _mouse(b, MOUSE_BUTTON_WHEEL_DOWN, Vector2(315, 180))
	_check(b.get("_overlay_kind") == "log", "%s: wheel leaves log overlay open" % theme)
	await _key(KEY_X)
	await _click(b, "FIGHT")
	_check(b.get("mode") == "fight", "%s: mouse opens Fight" % theme)
	var fight_cards := (b.get("_menu_area") as Control).get_children().map(func(btn: Button): return btn.text)
	await _click(b, "Back (Esc)")
	await _click(b, "SPECIAL")
	await _click(b, "SCAN")
	var intel: Dictionary = b.get("_scan")
	_check(b.get("_overlay_kind") == "scan" and not intel.get("weak_to", []).is_empty(), "%s: SCAN opens with matchups" % theme)
	_check(intel.get("uid", "") == (b.get("state") as BattleState).fighter(1).uid, "%s: SCAN identifies Spider-Man" % theme)
	if theme == "classic":
		await _capture("batch3_scan")
	await _key(KEY_ESCAPE)
	await _click(b, "FIGHT")
	_check((b.get("_menu_area") as Control).get_children().map(func(btn: Button): return btn.text) == fight_cards, "%s: Fight cards are identical after SCAN" % theme)
	var fighter := (b.get("state") as BattleState).fighter(0)
	if theme == "classic":
		var playback: Array = [
			{"type": "status", "side": 0, "uid": fighter.uid, "status": "sleep", "text": ""},
			{"type": "stat", "side": 0, "uid": fighter.uid, "stat": "def", "stage": 1, "text": "Iron Man's Defense rose!"},
		]
		b.call("_play", playback)
		await process_frame
		_check(b.get("_info")[0]["status"] == "sleep" and b.get("_shown_stages")[fighter.uid]["def"] == 1, "sleep and Defense indicators follow their playback events")
		await _capture("batch3_sleep_and_stat")
		b.call("_do_advance")
		await process_frame
		b.call("_set_status", 0, "")
		b.get("_shown_stages").clear()
		b.call("_show_fight")
	var former_pp := fighter.pp.duplicate()
	fighter.pp["laser"] = 0
	fighter.pp["mega_beam"] = 0
	b.call("_show_fight")
	_check((_button(b, "Laser") as Button).disabled, "%s: depleted move is displayed but disabled" % theme)
	await _key(KEY_RIGHT)
	_check(root.gui_get_focus_owner() == _button(b, "Flight Dive"), "%s: Right skips the unavailable card to a usable choice" % theme)
	await _key(KEY_LEFT)
	_check(root.gui_get_focus_owner() == _button(b, "Repulsor Jab"), "%s: Left returns through the sparse grid without focusing unavailable attacks" % theme)
	fighter.pp = former_pp
	await _click(b, "Back (Esc)")
	_check(b.get("mode") == "main", "%s: visible Back closes Fight" % theme)
	await _click(b, "SPECIAL")
	var side: RichTextLabel = b.get("_side_info")
	_check(side.text.begins_with("[color=#ff8a7a]Transform isn't unlocked yet."), "%s: Special prioritizes story lock reason" % theme)
	await _mouse(b, MOUSE_BUTTON_RIGHT, Vector2(315, 180))
	_check(b.get("mode") == "main", "%s: right-click closes Special" % theme)
	var state: BattleState = b.get("state")
	state.specials.append("transform")
	state.fighter(0).hp = BattleEngine.transform_cost(state.fighter(0))
	await _click(b, "SPECIAL")
	_check(side.text.begins_with("[color=#ff8a7a]Not enough HP"), "%s: low HP reason is first" % theme)
	await _key(KEY_X)
	state.fighter(0).hp = state.fighter(0).max_hp
	await _click(b, "SPECIAL")
	var back := _button(b, "Back (Esc)")
	_check(side.text.contains("War Machine Armor") and side.text.contains("Once per battle."), "%s: enabled Transform shows the name and use limit" % theme)
	_check(side.get_content_height() <= int(side.size.y) and not side.get_global_rect().intersects(back.get_global_rect()), "%s: all Transform text fits beside Back" % theme)
	var form_name := state.fighter(0).def.transform_name
	state.fighter(0).def.transform_name = "Widow's Bite Overcharge"
	b.call("_show_special")
	await process_frame
	_check(side.get_content_height() <= int(side.size.y), "%s: long Transform name fits its panel" % theme)
	state.fighter(0).def.transform_name = form_name
	b.call("_show_special")
	await process_frame
	var artifact_dir := OS.get_environment("HUMANMON_TEST_ARTIFACTS")
	if not artifact_dir.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(artifact_dir.path_join("transform-fixed-%s.png" % theme)) == OK, "%s: capture enabled Transform" % theme)
	await _key(KEY_DOWN)
	_check(root.gui_get_focus_owner() == _button(b, "Back (Esc)"), "%s: Down from Transform still reaches Back" % theme)
	await _click(b, "Back (Esc)")
	state.fighter(0).transformed = true
	await _click(b, "SPECIAL")
	_check(side.text.begins_with("[color=#ff8a7a]Iron Man has already transformed."), "%s: transformed reason is first" % theme)
	_check(side.get_content_height() <= int(side.size.y), "%s: Transform lock copy fits its panel" % theme)
	await _click(b, "Back (Esc)")

	await _click(b, "ITEMS")
	_check(bool(b.get("_bag_open")) and b.get("mode") == "stones", "%s: ITEMS opens the bag on its STONES pocket in a wild battle" % theme)
	await _click(b, "SUPPLIES")
	var turn := state.turn
	await _click(b, "Small Potion x2")
	_check(b.get("mode") == "items" and side.text.contains("Everyone is already at full HP."), "%s: full-health potion remains in Items" % theme)
	_check(state.turn == turn and int(state.bag["small_potion"]) == 2, "%s: impossible potion does not consume the item or turn" % theme)
	for code: Key in [KEY_ESCAPE, KEY_X]:
		await _click(b, "STONES")
		_check(b.get("mode") == "stones", "%s: the STONES pocket opens" % theme)
		await _key(code)
		_check(b.get("mode") == "main" and not bool(b.get("_bag_open")), "%s: %s closes the bag" % [theme, OS.get_keycode_string(code)])
		await _click(b, "ITEMS")
	await _click(b, "Back (Esc)")
	_check(b.get("mode") == "main" and not bool(b.get("_bag_open")), "%s: the bag's visible Back closes it" % theme)
	await _click(b, "TEAM")
	var team_focus := root.gui_get_focus_owner()
	await _key(KEY_RIGHT)
	_check(team_focus is Button and root.gui_get_focus_owner() == team_focus and (team_focus as Button).text.begins_with("Thor"), "%s: Right at the Team grid edge does not select Back" % theme)
	var saved_active := int(state.active[0])
	var knocked_out := state.fighter(0)
	var saved_hp := knocked_out.hp
	knocked_out.hp = 0
	state.active[0] = 1 - saved_active
	b.call("_show_team", false)
	await _frames(2)
	var slots := (b.get("_menu_area") as Control).get_children().filter(func(button: Button): return button.has_meta("fighter"))
	_check(slots.size() == 2 and slots[saved_active].disabled and slots[saved_active].text.contains("knocked out")
		and slots[saved_active].size.x == 290.0 and not slots[0].get_rect().intersects(slots[1].get_rect()),
		"%s: a disabled knocked-out Team card stays inside its column" % theme)
	knocked_out.hp = saved_hp
	state.active[0] = saved_active
	await _key(KEY_ESCAPE)

	b.call("_show_team", true)
	_check(_button(b, "Back (Esc)") == null, "%s: no Back during mandatory replacement" % theme)
	await _mouse(b, MOUSE_BUTTON_RIGHT, Vector2(310, 155))
	await _key(KEY_ESCAPE)
	_check(b.get("mode") == "replace", "%s: cancel cannot bypass mandatory replacement" % theme)
	state.result = "caught"
	b.call("_play", [{"type": "caught", "stone": "mind", "id": "spider_man"}])
	await _frames(3)
	var cards: Array = b.get("_info")
	var sprites: Array = b.get("_sprite")
	_check(not (cards[1]["node"] as Control).visible, "%s: caught presentation hides enemy HP and WILD badge" % theme)
	_check(not (sprites[1]["root"] as Control).visible, "%s: caught presentation keeps the opponent hidden" % theme)
	for i in range(10):
		if not b.get("_busy"):
			break
		b.call("_do_advance")
		await _frames(2)
	b.call("_after_events")
	await _frames(2)
	_check(b.get("mode") == "end" and not (cards[1]["node"] as Control).visible, "%s: caught result does not re-show the opponent card" % theme)
	state.result = "victory"
	(b.get("_popups") as Array).append({"text": "-10"})
	b.call("_show_end")
	_check((b.get("_popups") as Array).is_empty(), "%s: victory clears floating text" % theme)
	proxy.queue_free()
	await _frames(3)
