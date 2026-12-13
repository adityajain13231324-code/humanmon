extends SceneTree
## Six Stones playtest on the real screens (disposable save): Kogane's shrine court and Spider-Man,
## the Kogane Mart shop, the clinic's PC box, and Kratos at the glowing Route 1 pedestals.
## Windowed with HUMANMON_TEST_ARTIFACTS=<folder> it also saves screenshots there.
## godot --path . -s res://tests/six_stones_live.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://six_stones_live_%d.json" % Time.get_ticks_usec()
var shots := ""


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func shot(name: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless":
		return
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))


func ready_at(id: String) -> OverworldScreen:
	await process_frame
	await process_frame
	for _i in range(1200):
		var w := main.get("current") as OverworldScreen
		if w != null and w.map.id == id:
			if w.dialog.active and not bool(w.dialog.get("_choosing")):
				w.dialog.emit_signal("_next")
			if not w.busy:
				return w
		await process_frame
	check(false, "Ready at " + id)
	return null


func setup(id: String, cell: Vector2i, facing: String) -> OverworldScreen:
	story["map"] = id
	story["pos"] = [cell.x, cell.y]
	story["facing"] = facing
	main.call("show_overworld")
	return await ready_at(id)


## Talks to whoever is in front, answering choices with `choices` in order, and hands any
## full-screen menu that opens to `on_screen`. Returns every line heard.
func talk(w: OverworldScreen, choices: Array, on_screen := Callable()) -> String:
	var heard: Array[String] = []
	w.call("_interact")
	var handled := {}
	for _i in range(2400):
		if not is_instance_valid(w) or main.get("current") != w or not w.busy:
			break
		for c in w.get_children():
			if (c is ShopScreen or c is PcBoxScreen) and not handled.has(c.get_instance_id()):
				handled[c.get_instance_id()] = true
				if on_screen.is_valid():
					await on_screen.call(c)
		if bool(w.dialog.get("_choosing")):
			w.dialog.emit_signal("_picked", int(choices.pop_front()) if not choices.is_empty() else 1)
		elif w.dialog.active:
			var label: Label = w.dialog.get("_label")
			if label != null and not heard.has(label.text):
				heard.append(label.text)
			w.dialog.emit_signal("_next")
		await process_frame
	return "\n".join(heard)


func shop_scroll_fixture() -> void:
	var mock := ShopScreen.new()
	mock.main = main
	mock.story = Story.new_story("Mart scroll")
	Story.add_money(mock.story, 2000)
	var starting_cash := Story.money(mock.story)
	mock.shop_id = "kogane"
	root.add_child(mock)
	await process_frame
	mock._select_good(mock._goods.size() - 1)
	await shot("batch3_kogane_mart")
	var stock: Array = []
	for i in 9:
		stock.append({"id": "small_potion", "price": 12})
	stock.append({"id": "wake_bell", "price": 150})
	mock._shop = {"stock": stock}
	mock._set_mode("buy")
	mock.rows[0].grab_focus()
	for i in 9:
		var e := InputEventAction.new()
		e.action = "ui_down"
		e.pressed = true
		mock._input(e)
	check(mock._sel == 9 and mock._first_row == 4 and mock.rows[5].has_focus(), "Tenth Mart item remains visible on keyboard navigation")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = mock.get_global_transform_with_canvas() * Vector2(150, 220)
	mock._input(wheel)
	check(mock._sel == 8 and mock.rows[4].has_focus(), "Wheel moves to the preceding visible item")
	mock._select_good(9)
	mock.rows[5].pressed.emit()
	check(mock._picking and Story.money(mock.story) == starting_cash, "Opening the quantity box does not spend money")
	var fast_up := InputEventAction.new()
	fast_up.action = "ui_up"
	fast_up.pressed = true
	mock._input(fast_up)
	check(mock.qty == 11, "Up raises quantity by ten for a funded purchase")
	fast_up.action = "ui_down"
	mock._input(fast_up)
	check(mock.qty == 1, "Down lowers quantity by ten")
	mock._confirm_quantity()
	check(mock.story["bag"].get("wake_bell", 0) == 1 and Story.money(mock.story) == starting_cash - 150, "Buy row ten charges the right price")
	mock._tab_pressed(1)
	check(mock._goods.size() == 1 and mock._first_row == 0, "Sell rebuilds the viewport with owned stock")
	mock.rows[0].pressed.emit()
	mock._confirm_quantity()
	check(not mock.story["bag"].has("wake_bell") and Story.money(mock.story) == starting_cash - 75, "Sell trades the item at half price")
	await create_timer(0.38).timeout
	check(roundi(mock._display_money) == Story.money(mock.story), "Shop money roll ends on the exact amount")
	mock.story["bag"]["town_map"] = 1
	mock._set_mode("sell")
	check(mock._goods.is_empty(), "A key item is not available for sale")
	mock.story["money"] = 0
	mock._set_mode("buy")
	mock._select_good(0)
	mock.rows[0].pressed.emit()
	mock._confirm_quantity()
	check(Story.money(mock.story) == 0 and not mock.story["bag"].has("small_potion"), "An unaffordable purchase changes neither money nor stock")
	mock.queue_free()
	await process_frame


func _advance_battle(battle: Control, mode: String) -> bool:
	var deadline := Time.get_ticks_msec() + 10000
	while str(battle.get("mode")) != mode and Time.get_ticks_msec() < deadline:
		battle.call("_do_advance")
		await process_frame
	return str(battle.get("mode")) == mode


func _shy_wild_battle() -> void:
	var session: Dictionary = main.get("story_session")
	session["wild"] = [{"key": "shy_naruto", "id": "naruto", "level": 5, "map": "unused"}]
	var xp_before: Dictionary = story["humanmons"].duplicate(true)
	main.call("start_wild_battle", "naruto", 5, "shy_naruto", "shy")
	var battle: Control = main.get("current")
	check(await _advance_battle(battle, "main"), "Wild battle intro reaches the commands")
	var state: BattleState = battle.get("state")
	check(state.wild_mood == "shy" and state.awake_stones == ["reality"], "Story passes the mood and awake Reality Stone")
	battle.call("_show_stones")
	var stones: Array = (battle.get("_menu_area") as Control).get_children().filter(func(b: Button): return b.has_meta("stone"))
	check(stones.size() == 6 and stones.filter(func(b: Button): return b.get_child_count() == 1).size() == 1, "Only the awake Stone is marked")
	await shot("batch6_awake_stones")
	battle.call("_show_main")
	state.fighter(0).max_hp = 1000
	state.fighter(0).hp = 1000
	var attack := {"kind": "move", "move": state.fighter(0).moves[0]}
	battle.call("_do_action", attack)
	check(await _advance_battle(battle, "main"), "The shy hero stays through the first turn")
	for seed in 100:
		state.seed = seed
		var copy := state.clone()
		BattleEngine.take_turn(copy, attack)
		if copy.result == "wild_fled":
			break
	battle.call("_do_action", attack)
	check(await _advance_battle(battle, "end"), "Shy escape reaches the real Continue screen")
	if battle.get("mode") != "end":
		return
	await process_frame
	var info: Array = battle.get("_info")
	check(not (info[1]["node"] as Control).visible and state.result == "wild_fled", "The fleeing opponent and its HUD stay hidden")
	check((battle.get("log_lines") as Array).has("Naruto ran away!"), "The real battle shows the escape line")
	battle.call("_leave", false)
	await process_frame
	check((session["wild"] as Array).is_empty(), "The escaped hero is removed when returning to the map")
	check(story["humanmons"] == xp_before and not Story.has(story, "first_catch"), "The player gets neither XP nor a recruit")


func run() -> void:
	shots = OS.get_environment("HUMANMON_TEST_ARTIFACTS")
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["music"] = false
	settings["sound"] = false
	settings["ambience"] = false
	settings["clock"] = "day"
	settings["weather"] = false
	main.call("music", "")
	main.call("ambience_stop")
	story = Story.new_story("Stones QA")
	Story.set_flag(story, "intro_done")
	Story.set_flag(story, "start_thought")
	Story.set_flag(story, "route1_spar_complete")
	Story.give_starter(story, "iron_man")
	Story.add_caught(story, "batman", 9, 30)
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)

	await shop_scroll_fixture()

	# --- Kogane: arrive from the west gate, then the shrine court
	var w := await setup("kogane_crossing", Vector2i(1, 34), "right")
	await shot("01_kogane_gate")
	w.player.place(Vector2i(13, 33))
	w.player.face("up")
	await shot("02_kogane_square")
	w.player.place(Vector2i(62, 17))
	w.player.face("up")
	await shot("03_shrine_court_spider_man")
	var said := await talk(w, [1])
	check(said.contains("trust"), "Spider-Man explains his trust test")
	check(not Story.has(story, "spider_man_trusted"), "Saying NOT YET starts no battle")
	w.player.place(Vector2i(58, 44))
	w.player.face("down")
	await shot("04_koi_garden")

	# --- Kogane Mart: buy two Small Potions
	w = await setup("kogane_mart", Vector2i(6, 9), "up")
	await shot("05_kogane_mart")
	w.player.place(Vector2i(3, 5))
	w.player.face("up")
	var money_before := Story.money(story)
	var potions_before := int((story.get("bag", {}) as Dictionary).get("small_potion", 0))
	said = await talk(w, [], func(s: ShopScreen):
		s.call("_tab_pressed", 0)
		await process_frame
		s.rows[0].grab_focus()
		s.rows[0].pressed.emit()
		var more := InputEventAction.new()
		more.action = "ui_right"
		more.pressed = true
		s._input(more)
		await shot("06_shop_buy")
		more.action = "ui_accept"
		s._input(more)
		await shot("07_shop_bought")
		s.call("_tab_pressed", 1)
		await process_frame
		if not s.rows.is_empty() and s.rows[0].visible:
			s.rows[0].grab_focus()
		await shot("08_shop_sell")
		s.close())
	check(said.contains("Kogane Mart"), "The clerk greets you before the shop opens")
	check(Story.money(story) == money_before - 200, "Two Small Potions cost G200")
	check(int((story.get("bag", {}) as Dictionary).get("small_potion", 0)) == potions_before + 2, "They are in the bag")

	# --- Kogane Clinic: heal, then the PC box
	w = await setup("kogane_clinic", Vector2i(8, 7), "up")
	said = await talk(w, [0, 0], func(s: PcBoxScreen):
		await shot("09_pc_box")
		s.call("_pick", "team", 1)
		s._action_buttons[0].pressed.emit()
		s.call("_pick", "box", 0)
		await shot("10_pc_box_moved")
		s.close())
	check((story.get("box", []) as Array).has("batman") and not (story["party"] as Array).has("batman"), "Batman was moved into the PC box")

	# --- Route 1: the Ink Warden woke Reality, so Kratos waits at the glowing pedestals
	Story.set_flag(story, "sable_ink_warden_defeated")
	Story.awaken_for_flag(story, "sable_ink_warden_defeated")
	w = await setup("route1", Vector2i(6, 8), "up")
	var kratos_seen := w.npcs.has("route1_kratos")
	check(kratos_seen, "Kratos stands at the pedestals once a Stone is awake")
	check(w.find_child("PedestalGlow", true, false) != null, "The Reality pedestal glows")
	w.player.place(Vector2i(7, 7))
	w.player.face("up")
	await shot("11_pedestals_kratos")
	said = await talk(w, [1])
	check(said.contains("Show me"), "Kratos sets his test")
	w.call("_open_menu")
	await create_timer(1.6).timeout
	await shot("12_pause_money_stones")
	var menu = w.get("menu")
	if menu != null:
		menu.call("_close", "")
	await _shy_wild_battle()

	main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("SIX STONES LIVE: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
