extends SceneTree
## PC storage through the game's menu and save code, with a disposable profile.

const MAIN := preload("res://scenes/boot/main.tscn")
const SAVE := "user://pc_box_batch7_test.json"
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL PC BOX: ", label)


func consistent(story: Dictionary) -> bool:
	var before: Array = story["box"].duplicate()
	var pages := Story.box_layout(story)
	var flat := []
	for page: Array in pages:
		for id: String in page:
			if id != "":
				flat.append(id)
	return pages == story["box_slots"] and flat == before and flat.all(func(id): return not story["party"].has(id))


func _choose_move(pc: PcBoxScreen, side: String, slot: int) -> void:
	var cards := pc.team_buttons if side == "team" else pc.box_buttons
	cards[slot].grab_focus()
	cards[slot].pressed.emit()
	pc._action_buttons[0].pressed.emit()


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	var main := MAIN.instantiate()
	main.set("save_path", SAVE)
	root.add_child(main)
	var db: ContentDB = main.get("content")
	var story := Story.new_story("Ava")
	Story.give_starter(story, "iron_man")
	Story.set_flag(story, "intro_done")
	var roster := ContentDB.ROSTER.slice(0, 18)
	for id: String in roster.slice(1):
		Story.recruit(story, id, 5 + roster.find(id))
	story.erase("box_slots")
	story.erase("box_names")
	story["hp"] = {"iron_man": 11, "black_widow": 12}
	var legacy: Array = story["box"].duplicate()
	var clean := Story.clean(story, db)
	check(clean["box"] == legacy and clean["box_slots"][0].slice(0, 12) == legacy, "legacy flat store migrates in its original order")
	check(clean["box_slots"].size() == 8 and clean["box_slots"].all(func(page: Array): return page.size() == 30), "eight boxes hold thirty cells each")
	var damaged := clean.duplicate(true)
	damaged["box_slots"][0][0] = "not_a_hero"
	check(Story.clean(damaged, db)["box_slots"][0][0] == legacy.front(), "mismatched cells rebuild from the flat list")
	var unknown: Array = []
	for i in 32:
		unknown.append("old_%d" % i)
	check(Story.box_layout({"box": unknown})[1].slice(0, 2) == ["old_30", "old_31"], "legacy overflow fills the next page")

	var pc := PcBoxScreen.new()
	pc.main = main
	pc.story = clean
	main.add_child(pc)
	await create_timer(0.2).timeout
	check(pc.box_buttons.size() == 30 and pc.team_buttons.size() == 6 and pc.team_buttons[0].has_focus(), "real menu opens focused with six team and thirty box cards")
	var out := OS.get_environment("HUMANMON_TEST_ARTIFACTS")
	if not out.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var rendered := root.get_texture().get_image()
		check(rendered.save_png(out.path_join("pc_box.png")) == OK, "full PC Box screenshot")
		var stage := rendered.get_region(Rect2i(484, 76, 128, 95) if rendered.get_width() == 640 else Rect2i(968, 152, 256, 190))
		var accents := 0
		for y in range(0, stage.get_height(), 4):
			for x in range(0, stage.get_width(), 4):
				var c := stage.get_pixel(x, y)
				if c.r > 0.5 and c.r > c.g * 1.4:
					accents += 1
		check(accents > 10, "rendered portrait contains Iron Man's armor colors")
	check(consistent(clean), "flat and slotted storage initially match")
	for id: String in ContentDB.ROSTER:
		var tex := HeroIcon.texture(id)
		check(ResourceLoader.exists(HeroIcon.PATH % id) and tex.get_size() == Vector2(80, 40), "two-frame icon for " + id)
	check(HeroIcon.texture("missing_hero").get_size() == Vector2(80, 40), "missing icon uses a safe placeholder")

	_choose_move(pc, "team", 0)
	pc.box_buttons[14].pressed.emit()
	check(consistent(clean) and not clean["party"].has("iron_man") and clean["box_slots"][0][14] == "iron_man", "deposit into the exact selected box slot")
	check(clean["hp"]["iron_man"] == 11, "deposit keeps HP")
	var notice: Control = main.get("_toast_overlay")
	check(str(notice.get("message")) == "Iron Man moved to BOX 1" and notice.mouse_filter == Control.MOUSE_FILTER_IGNORE, "successful deposit shows a passive destination notice")
	Story.clear_party_hp(clean)
	check(clean["hp"]["iron_man"] == 11, "healing the team preserves stored HP")
	_choose_move(pc, "box", 14)
	pc.team_buttons[5].pressed.emit()
	check(consistent(clean) and clean["party"].back() == "iron_man" and clean["box_slots"][0][14] == "", "withdraw into the last team space")
	_choose_move(pc, "box", 0)
	pc.team_buttons[0].pressed.emit()
	check(consistent(clean) and clean["party"][0] == legacy[0] and clean["box_slots"][0][0] == "captain_america", "full team can swap without exceeding six")
	_choose_move(pc, "box", 0)
	pc._change_box(1)
	pc.box_buttons[17].pressed.emit()
	check(consistent(clean) and clean["box_slots"][0][0] == "" and clean["box_slots"][1][17] == "captain_america", "carry a hero across boxes")
	_choose_move(pc, "box", 17)
	pc._cancel()
	check(consistent(clean) and not pc._holding() and clean["box_slots"][1][17] == "captain_america", "cancel carry keeps original location")
	pc._show_rename()
	pc._name_input.text_submitted.emit("River Guard 99")
	check(pc._names[1] == "River Guar" and consistent(clean), "rename enforces ten characters")
	pc._change_box(-1)
	pc._sort_box()
	var top_level := Progression.level_of(clean, clean["box_slots"][0][0])
	check(consistent(clean) and top_level >= Progression.level_of(clean, clean["box_slots"][0][1]), "sort by descending level")
	pc._sort_box()
	var first := db.get_character(clean["box_slots"][0][0]).name
	var second := db.get_character(clean["box_slots"][0][1]).name
	check(consistent(clean) and first.nocasecmp_to(second) <= 0, "sort by name")
	pc._sort_box()
	check(consistent(clean) and pc._sort_index == 2, "third sort cycles to Stone")
	var hero := db.get_character("iron_man")
	var moves := " ".join(pc._move_lines(hero, 3)).to_lower()
	check(moves.contains("opens at lv") and not moves.contains("effective") and not moves.contains("weak"), "details explain level gates without effectiveness")
	check(pc._move_lines(hero, 30).size() == Progression.MOVE_SLOTS, "a hero shows the four moves it knows")
	pc._pick("box", 0)
	pc._action_buttons[1].pressed.emit()
	await process_frame
	check(is_instance_valid(pc._summary) and pc._summary.page == "summary" and pc._summary.summary_override.size() == 1, "boxed hero opens the existing Summary")
	var preview: PauseMenu = pc._summary
	var preview_id: String = preview.summary_override[0]
	clean["humanmons"][preview_id]["xp"] = 50
	await create_timer(0.08).timeout
	check(float(preview.get("_xp_display")) < 50.0, "Summary animates a new experience amount")
	await create_timer(0.25).timeout
	check(is_equal_approx(float(preview.get("_xp_display")), 50.0), "Summary reaches the exact experience amount")
	pc._summary._back()
	check(pc._summary == null and pc._controls.visible, "closing Summary immediately restores PC input")
	var solo := {"party": ["iron_man"], "box": []}
	check(not Story.box_move(solo, Vector2i(-1, 0), Vector2i(0, 0)), "cannot deposit the last active hero")
	check(not Story.box_move(clean, Vector2i(0, 0), Vector2i(-1, 6)), "cannot use a seventh team slot")
	check(Story.recruit(clean, "naruto", 11) == "box" and consistent(clean), "full-team recruit goes to first open box cell")
	check(SaveGame.save_file(SAVE, {"story": clean}) == "", "save the tested layout to disk")
	var reload: Dictionary = SaveGame.load_file(SAVE, db)["progress"]["story"]
	check(consistent(reload) and reload["box_names"][1] == "River Guar" and reload["box_slots"][1][17] == "captain_america", "save reload preserves names, addresses and flat order")
	check(reload["hp"]["iron_man"] == 11 and Progression.level_of(reload, "naruto") == 11, "HP and levels survive reload")
	pc.close()
	await create_timer(0.21).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("PC BOX: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
