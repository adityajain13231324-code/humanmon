extends SceneTree
const DEX := preload("res://scripts/overworld/humandex_screen.gd")
var main: Control
var checks := 0
var failures := 0
var artifacts := OS.get_environment("HUMANMON_MENU_ARTIFACTS")


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", why)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func tap(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e, true)
		await process_frame
	await frames(2)


func capture(name: String) -> void:
	if artifacts.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	check(not im.is_empty() and im.save_png(artifacts.path_join(name + ".png")) == OK, "rendered " + name)


func wait_overworld() -> OverworldScreen:
	await frames(3)
	for i in 180:
		var w := main.get("current") as OverworldScreen
		if w != null:
			if not w.busy:
				return w
			if w.dialog.active:
				await tap(KEY_Z)
		await process_frame
	check(false, "Story screen did not become ready")
	return null


func open_dex(w: OverworldScreen) -> Control:
	await tap(KEY_ESCAPE)
	if w.menu == null:
		check(false, "Escape opened pause")
		return null
	for _i in PauseMenu.ITEMS.find("DEX"):
		await tap(KEY_DOWN)
	await tap(KEY_Z)
	for kid in w.menu.get_children():
		if kid.get_script() == DEX:
			return kid
	check(false, "Humandex opened from Story menu")
	return null


## The encounter "!" animation runs on real time, so wait by the clock (up to 8 s), not a frame count.
func wait_battle() -> BattleState:
	var until := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < until:
		var c: Control = main.get("current")
		if c != null and c.get_script().resource_path == "res://scripts/ui/battle_screen.gd":
			return c.get("state") as BattleState
		await process_frame
	check(false, "Wild battle did not open")
	return null


func check_hero_summary(story: Dictionary) -> void:
	var party: Array = story["party"]
	party.append("thor")
	await tap(KEY_ESCAPE)
	var w := main.get("current") as OverworldScreen
	var menu := w.menu as PauseMenu
	await tap(KEY_Z)
	await tap(KEY_Z)
	check(menu.page == "team_actions", "confirming a socket opens the team actions")
	await tap(KEY_Z)
	check(menu.page == "summary" and menu._sprite_for == "iron_man", "summary opens on the selected hero")
	var d := (main.get("content") as ContentDB).get_character("iron_man")
	check(menu._summary_access(d, d.moves.find("mega_beam"), 5) == "Learns at Lv 12", "summary shows the locked move level")
	check(menu._summary_next(d, 5) == "Next: Flight Dive at Lv 8", "summary names the next move it will learn")
	await capture("batch5_hero_summary")
	await tap(KEY_RIGHT)
	check(menu._sub == 1 and menu._sprite_for == "thor", "Right shows the next hero")
	await tap(KEY_LEFT)
	check(menu._sub == 0 and menu._sprite_for == "iron_man", "Left shows the previous hero")
	await tap(KEY_ESCAPE)
	check(menu.page == "team", "Escape returns to the gauntlet")
	await tap(KEY_Z)
	await tap(KEY_DOWN)
	await tap(KEY_Z)
	check(menu.page == "team" and menu._swap_from == 0, "Switch Order picks up the original socket")
	await tap(KEY_UP)
	await tap(KEY_Z)
	check(party == ["thor", "iron_man"], "second socket swaps the lead through Switch Order")
	party.assign(["iron_man"])
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)


func check_field_tonics(w: OverworldScreen, story: Dictionary) -> void:
	var old_bag: Dictionary = story.get("bag", {}).duplicate()
	var old_hp: Dictionary = story.get("hp", {}).duplicate()
	story["bag"] = {"power_tonic": 1, "star_salve": 1}
	story["hp"] = {"iron_man": 1}
	await tap(KEY_ESCAPE)
	var menu := w.menu as PauseMenu
	menu._open_page("bag")
	menu._sub = menu._pocket_items().find("power_tonic")
	check(not menu._bag_can_use(), "field bag marks power tonic battle-only")
	menu._bag_use()
	check(int(story["bag"]["power_tonic"]) == 1 and menu._toast.contains("for a battle"), "field refuses the tonic with a message")
	menu._sub = menu._pocket_items().find("star_salve")
	check(menu._bag_can_use(), "field bag offers Star Salve for an injured hero")
	menu._bag_use()
	var maximum := menu._hp_for("iron_man").y
	menu._bag_apply()
	check(story["hp"]["iron_man"] == maximum and not story["bag"].has("star_salve"), "field salve tops off HP and consumes one salve")
	var save_path := "user://batch5_item_fixture_%d.json" % OS.get_process_id()
	SaveGame.save_file(save_path, {"story": story})
	var loaded := SaveGame.load_file(save_path, main.get("content"))
	check(loaded["progress"]["story"]["bag"] == {"power_tonic": 1}, "battle-only item survives save and reload")
	story["bag"] = old_bag
	story["hp"] = old_hp
	menu._close("")
	await process_frame


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		root.unfocusable = true
	main = load("res://scenes/boot/main.tscn").instantiate()
	var path := "user://field_menus_%d.json" % OS.get_process_id()
	main.set("save_path", path)
	main.set("wild_spawns", false)
	root.add_child(main)
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	main.call("begin_story", "Ava")
	var story: Dictionary = main.get("progress")["story"]
	Story.set_flag(story, "start_thought")
	Story.give_starter(story, "iron_man")
	main.call("save_now")
	var w := await wait_overworld()
	if w == null:
		quit(1)
		return
	await check_field_tonics(w, story)
	await check_hero_summary(story)
	var dex := await open_dex(w)
	if dex == null:
		quit(1)
		return
	check(dex.get("_catalog").size() == 57, "Journal uses the Story species (wild incl. the 5 Bamboo Grove heroes, the Skysteps' Boba Fett and Loki, Chapter 3's Hulk, Darth Vader, Aerith and Goku and the 34 new heroes and villains, starters, trust heroes incl. Dio, Minato from the Pagoda), not Arena picks")
	check(dex.call("observed", "iron_man") == 2 and not story.has("caught"), "Legacy starter counts as linked without catch array")
	check(dex.call("observed", "spider_man") == 0 and not dex.get("_catalog").has("gojo_satoru"), "Fresh species hidden and Arena-only fighters excluded")
	var art := dex.get("_sprite") as Control
	check(art.get_rect().end.y < 185.0, "Portrait clears the location line")
	await capture("humandex-linked")
	await tap(KEY_Z)
	check(bool(dex.get("_notes_page")) and not bool(dex.get("_form")), "Z first shows Prof. Hale's field notes")
	await tap(KEY_Z)
	check(bool(dex.get("_form")) and dex.get("_sprite") != null, "Alt form preview toggles from keyboard")
	await tap(KEY_RIGHT)
	check(dex.get("_filter") == 1 and dex.get("_visible").size() == 1, "Seen filter lists observed and linked species")
	await tap(KEY_RIGHT)
	check(dex.get("_filter") == 2 and dex.get("_visible").size() == 1, "Linked filter shows partners only")
	await tap(KEY_ESCAPE)
	check(w.menu != null and not bool(w.menu.get("_journal_open")), "Back returns to original pause menu")
	await tap(KEY_ESCAPE)
	check(w.menu == null, "Second Back returns to walking")
	var wild := w.spawn_wild_at("spider_man", w.player.cell + Vector2i.RIGHT, 4)
	check(wild != null, "Wild actor created via game path")
	if wild == null:
		quit(1)
		return
	w.call("_start_wild", wild)
	var battle := await wait_battle()
	if battle == null:
		quit(1)
		return
	check((story.get("field_seen", []) as Array) == ["spider_man"], "Story encounter records this species before battle")
	main.call("story_battle_done", battle, true)
	w = await wait_overworld()
	if w == null:
		quit(1)
		return
	dex = await open_dex(w)
	if dex == null:
		quit(1)
		return
	check(dex.call("observed", "spider_man") == 1 and not (story["party"] as Array).has("spider_man"), "Flee leaves a sighting, not a catch")
	await tap(KEY_RIGHT)
	check(dex.get("_visible").size() == 2, "Seen filter now includes the wild encounter")
	await tap(KEY_DOWN)
	await capture("humandex-seen")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	main.call("start_wild_battle", "spider_man", 4, "qa_spider")
	battle = await wait_battle()
	if battle == null:
		quit(1)
		return
	battle.result = "caught"
	main.call("story_battle_done", battle, false)
	w = await wait_overworld()
	if w == null:
		quit(1)
		return
	var data: Dictionary = SaveGame.load_file(path, main.get("content"))["progress"]
	var reloaded: Dictionary = data["story"]
	check((reloaded["caught"] as Array).has("spider_man") and reloaded["field_seen"] == ["spider_man"], "Catch and unique sighting survive disk reload")
	main.set("progress", data)
	main.call("show_arena")
	var before: Dictionary = reloaded.duplicate(true)
	await frames(4)
	var arena: Control = main.get("current")
	arena.call("_toggle", "iron_man")
	check(before == reloaded, "Arena selection never changes Story field journal")
	main.call("show_overworld")
	w = await wait_overworld()
	if w == null:
		quit(1)
		return
	dex = await open_dex(w)
	if dex == null:
		quit(1)
		return
	check(dex.call("observed", "spider_man") == 2, "Reloaded catch displays as linked")
	await tap(KEY_ESCAPE)
	await tap(KEY_UP)
	await tap(KEY_Z)
	var menu: PauseMenu = w.menu
	check(menu != null and menu.page == "bag", "Bag opened from the same pause menu")
	if menu == null:
		quit(1)
		return
	reloaded["play_seconds"] = 3723.5
	var card: Dictionary = menu.call("_pause_card")
	check(card["time"] == "1:02:03" and card["name"] == reloaded["name"], "Pause card shows saved elapsed play time and the player name")
	check(card["party"] == reloaded["party"] and card["money"] == Story.money(reloaded) and card["awake"] == Story.awake_stones(reloaded).size(), "Pause card reflects active heroes, money and awakened Stones")
	var cleaned := Story.clean(reloaded, main.get("content"))
	check(is_equal_approx(float(cleaned["play_seconds"]), 3723.5), "Story repair preserves fractional play time")
	check(Story.play_time_text(Story.new_story("Old")) == "0:00:00", "older stories can display play time before it has been recorded")
	reloaded.erase("hp")
	var bag: Dictionary = reloaded["bag"]
	reloaded["bag"] = {}
	await tap(KEY_Z)
	check(menu.page == "bag" and menu._pocket_items().is_empty(), "empty supplies render and ignore item use")
	var stocked := {}
	for id: String in (main.get("content") as ContentDB).items:
		stocked[id] = 2
	reloaded["bag"] = stocked
	for i in PauseMenu.BAG_ROWS:
		await tap(KEY_DOWN)
	check(menu._sub == PauseMenu.BAG_ROWS and menu._bag_first() == 1, "supplies scroll when the cursor reaches the bottom")
	await tap(KEY_UP)
	check(menu._sub == PauseMenu.BAG_ROWS - 1 and menu._bag_first() == 1, "moving within the window keeps its scroll position")
	await capture("bag-stocked")
	reloaded["bag"] = bag
	menu.call("_set_cursor", 0)
	var count := int(bag["small_potion"])
	await tap(KEY_Z)
	check(menu.page == "bag" and int(bag["small_potion"]) == count, "A full team cannot waste a potion")
	var cap: Vector2i = menu.call("_hp_for", "spider_man")
	reloaded["hp"] = {"spider_man": cap.y - 8}
	await capture("bag-supplies")
	await tap(KEY_Z)
	check(menu.page == "bag_target" and menu.get("_sub") == 1, "Target defaults to the first injured partner, not the lead")
	var old_sprite: Node = (menu.get("_sprites") as Array).front()
	await frames(7)
	check(is_instance_valid(old_sprite) and (menu.get("_sprites") as Array).front() == old_sprite, "Portrait remains alive across frames")
	check(float(menu.get("_toast_t")) == 0.0, "New treatment preview clears an old warning")
	await capture("bag-hp-preview")
	menu.call("_set_cursor", 0)
	await tap(KEY_Z)
	check(menu.page == "bag_target" and int(bag["small_potion"]) == count, "Selecting full-health lead spends nothing")
	menu.call("_set_cursor", 1)
	await tap(KEY_Z)
	check(int(bag["small_potion"]) == count - 1 and int(reloaded["hp"]["spider_man"]) == cap.y, "Healing caps at max and spends exactly one item")
	await tap(KEY_ESCAPE)
	await tap(KEY_RIGHT)
	check(menu.get("_pocket") == 1 and menu.call("_pocket_items").size() == 6, "All six stones still get their own pocket")
	await tap(KEY_Z)
	check(int(bag["small_potion"]) == count - 1, "Reading a stone never consumes an item")
	var before_title: Vector2i = w.player.cell
	await tap(KEY_ESCAPE)
	check(menu.page == "main", "Back from Bag returns to pause")
	var title := PauseMenu.ITEMS.find("TITLE")
	for i in posmod(title - menu.index, PauseMenu.ITEMS.size()):
		await tap(KEY_DOWN)
	await tap(KEY_Z)
	check(menu.page == "confirm_title", "Title still requests confirmation after adding Humandex")
	await tap(KEY_LEFT)
	await tap(KEY_Z)
	var focus := root.gui_get_focus_owner() as Button
	check(focus != null and focus.text == "Continue Story", "Going to title exposes Continue Story")
	await tap(KEY_Z)
	w = await wait_overworld()
	check(w != null and w.player.cell == before_title, "Continue restores the same position")
	print("FIELD MENUS: %d checks, %d failures" % [checks, failures])
	main.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
