extends Node
## Graphical smoke test: drives the REAL screens with simulated key presses
## and saves screenshots to docs/screenshots/ when a window exists. Exit code 1 on failure.
## Run windowed:  Godot.exe --path <project> res://tests/ui_smoke.tscn

var main: Control
var failures: Array[String] = []
var checks := 0
var headless := false


const SMOKE_SAVE := "user://smoke_test_save.json"


func _ready() -> void:
	headless = DisplayServer.get_name() == "headless"
	var dir := ProjectSettings.globalize_path("res://docs/screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	if not headless:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".png"):
				DirAccess.remove_absolute(dir.path_join(f))
	AudioServer.set_bus_mute(0, true)   # keep the speakers quiet while testing
	# Use a separate save file so the test never touches the owner's real save.
	if FileAccess.file_exists(SMOKE_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SMOKE_SAVE))
	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", SMOKE_SAVE)
	add_child(main)
	await run()
	print("UI SMOKE: %d checks, %d failures" % [checks, failures.size()])
	for f in failures:
		print("  FAIL: " + f)
	main.queue_free()
	await frames(3)
	if FileAccess.file_exists(SMOKE_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SMOKE_SAVE))
	get_tree().quit(0 if failures.is_empty() else 1)


func check(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures.append(what)
		printerr("FAIL: " + what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func key(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = pressed
		Input.parse_input_event(e)
		await get_tree().process_frame
	await frames(2)


func shot(name: String) -> void:
	await frames(20)   # let small animations finish
	if headless:
		return
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://docs/screenshots/%s.png" % name))


func eq_check(a: Variant, b: Variant, what: String) -> void:
	check(a == b, "%s (got %s)" % [what, str(a)])


func screen() -> Control:
	return main.get("current")


func mode() -> String:
	return str(screen().get("mode"))


func msg() -> String:
	return (screen().get("_msg") as Label).text


func st() -> BattleState:
	return screen().get("state")


## Press Z through messages until the screen shows one of `modes`.
func advance_until(modes: Array, cap: int = 60) -> void:
	var n := 0
	await frames(2)
	while not (mode() in modes) and n < cap:
		await key(KEY_Z)
		n += 1


func run() -> void:
	await shot("01_launch")
	await key(KEY_ENTER)
	check(screen().name == "Arena", "Enter on the start screen opens the arena")
	await shot("02_arena")
	var lv_buttons := screen().find_children("*", "Button", true, false).filter(func(b): return (b as Button).text.contains("Lv1"))
	check(lv_buttons.size() >= 6, "arena shows each Humanmon's level (%d buttons with Lv1)" % lv_buttons.size())
	# Iron Man is 5 XP short of level 2, so this first win levels him up.
	(main.get("progress") as Dictionary)["humanmons"]["iron_man"]["xp"] = 15
	await key(KEY_Z)                                   # START BATTLE is focused
	check(screen().name == "Battle", "Z on START BATTLE opens a battle")
	await frames(3)
	check(mode() == "message" and msg().contains("appears"), "battle opens with a message (got '%s')" % msg())
	var me_sprite: FighterSprite = (screen().get("_sprite") as Array)[0]["tex"]
	var foe_box: Panel = (screen().get("_sprite") as Array)[1]["box"]
	await shot("03_battle_start")
	check(me_sprite.visible and me_sprite.has_sheet(), "Iron Man is drawn from his sprite sheet")
	check(foe_box.visible, "Smudge Blot (no art yet) is still a placeholder box")
	await advance_until(["main"])
	check(mode() == "main", "after the opening messages: the action menu")
	check(msg().contains("What will Iron Man do?"), "menu asks what Iron Man will do")
	eq_check(((screen().get("_info") as Array)[0]["level"] as Label).text, "Lv1", "Iron Man's box shows Lv1")
	await shot("04_main_menu")

	# FIGHT menu, look at Laser's info, back out, then use it.
	await key(KEY_Z)
	check(mode() == "fight", "Z on FIGHT opens the move list")
	await key(KEY_RIGHT)
	var info: RichTextLabel = screen().get("_side_info")
	var lower := info.text.to_lower()
	check(not lower.contains("effective") and not lower.contains("damage on"), "the FIGHT menu hides how well a move works (ideas.txt) (got '%s')" % info.text)
	check(info.text.contains("Uses 15/15"), "Laser shows its uses 15/15")
	check(info.visible and info.size.x >= 90 and info.size.y >= 40, "the move info box is visible (size %s)" % str(info.size))
	await shot("05_fight_menu")
	await key(KEY_ESCAPE)
	check(mode() == "main", "Esc goes back to the action menu")
	await key(KEY_Z)
	await key(KEY_RIGHT)
	var before_turn := st().turn
	await key(KEY_Z)
	check(mode() == "message" and msg().contains("used Laser"), "using Laser shows 'Iron Man used Laser!' (got '%s')" % msg())
	check(st().turn == before_turn + 1, "one press played exactly one turn")
	check(me_sprite.history.has("attack"), "Iron Man plays his attack animation (%s)" % str(me_sprite.history))
	await shot("06a_attack_hit")   # about 1/3 second in: the beam is firing
	await frames(30)
	check(me_sprite.anim == "idle", "after the attack Iron Man is back to idle")
	await key(KEY_Z)
	check(msg() == "It's super effective!", "next message: It's super effective! (got '%s')" % msg())
	await shot("06_super_effective")
	await key(KEY_Z)
	check(msg().contains("took 105 damage"), "next message shows the damage number (got '%s')" % msg())
	var saw_level := false
	var guard := 0
	while mode() != "end" and guard < 60:
		if msg() == "Iron Man grew to level 2!" and not saw_level:
			saw_level = true
			await shot("07a_level_up")
		await key(KEY_Z)
		guard += 1
	check(st().result == "victory", "First Fight is won with one Laser")
	var lines: Array = screen().get("log_lines")
	check(lines.has("Your team got 10 XP!"), "after the win: 'Your team got 10 XP!'")
	check(saw_level, "after the win: 'Iron Man grew to level 2!'")
	check((main.get("sfx_log") as Array).has("level_up"), "level-up sound played")
	eq_check(Progression.level_of(main.get("progress"), "iron_man"), 2, "Iron Man is level 2 in the save")
	check(FileAccess.file_exists(SMOKE_SAVE) and FileAccess.get_file_as_string(SMOKE_SAVE).contains("\"level\": 2"), "the save file was written")
	var log: Array = main.get("sfx_log")
	for snd in ["send_out", "attack", "hit_super", "faint", "victory", "menu_select", "menu_move"]:
		check(log.has(snd), "sound '%s' was played" % snd)
	check(mode() == "end" and msg() == "YOU WON!", "win screen says YOU WON!")
	await shot("07_victory")

	# Fight again = completely fresh battle.
	var old := st()
	await key(KEY_Z)
	await frames(3)
	check(st() != old and st().turn == 1 and st().fighter(1).hp == st().fighter(1).max_hp, "Fight again starts a fresh battle")
	eq_check(st().fighter(0).level, 2, "the next battle uses Iron Man's new level")
	await advance_until(["main"])

	# Overlays
	await key(KEY_TAB)
	check(str(screen().get("_overlay_kind")) == "chart", "Tab opens the Stone chart")
	await shot("09_chart")
	await key(KEY_TAB)
	check(screen().get("_overlay") == null, "Tab closes it")
	await key(KEY_L)
	check(str(screen().get("_overlay_kind")) == "log", "L opens the message list")
	await shot("10_log")
	await key(KEY_X)
	check(screen().get("_overlay") == null, "X closes it")

	# The 6 buttons
	var labels: Array = []
	for b in (screen().get("_menu_area") as Control).get_children():
		if b is Button:
			labels.append((b as Button).text)
	eq_check(labels, ["FIGHT", "GUARD", "SPECIAL", "TEAM", "ITEMS", "YIELD"], "main menu has the 6 buttons")

	# GUARD -> Block / Dodge / Counter (Dodge and Counter still locked at level 2)
	await key(KEY_RIGHT)
	await key(KEY_Z)
	check(mode() == "guard", "GUARD opens the guard menu")
	var gb: Array = []
	for b in (screen().get("_menu_area") as Control).get_children():
		if b is Button:
			gb.append([(b as Button).text, (b as Button).disabled])
	eq_check(gb, [["BLOCK", false], ["DODGE  Lv8", true], ["COUNTER  Lv15", true]], "guard menu: Block open, Dodge and Counter locked")
	check((screen().get("_side_info") as RichTextLabel).text.to_lower().contains("half"), "Block's info explains it")
	var gi: RichTextLabel = screen().get("_side_info")
	check(gi.visible and gi.size.x >= 90 and gi.size.y >= 40, "the guard info box is visible (size %s)" % str(gi.size))
	await shot("16_guard_menu")
	await key(KEY_ESCAPE)
	check(mode() == "main", "Esc leaves the guard menu")

	# SPECIAL -> TRANSFORM
	await key(KEY_RIGHT)
	await key(KEY_RIGHT)
	await key(KEY_Z)
	check(mode() == "special", "SPECIAL opens the special menu")
	check((screen().get("_side_info") as RichTextLabel).text.contains("War Machine Armor"), "Transform info names the new form")
	await shot("13_special_menu")
	await key(KEY_Z)
	check(msg().contains("transforms"), "Transform message (got '%s')" % msg())
	await frames(40)
	await shot("14_transformed")
	var sp2: FighterSprite = (screen().get("_sprite") as Array)[0]["tex"]   # this battle's sprite (Fight again made a new screen)
	var atlas: AtlasTexture = sp2.get("_atlas")
	check(sp2.has_sheet() and atlas.atlas.resource_path.ends_with("iron_man_war_machine.png"), "Iron Man now shows the War Machine sheet")
	await advance_until(["main"])
	check(st().fighter(0).transformed, "Iron Man stays transformed")

	# ITEMS -> Small Potion -> Iron Man
	await key(KEY_DOWN)
	await key(KEY_RIGHT)
	await key(KEY_Z)
	check(mode() == "items", "ITEMS opens the bag")
	await shot("15_items")
	await key(KEY_Z)
	check(mode() == "item_target", "picking a potion asks who to use it on")
	var hp_before := st().fighter(0).hp
	await key(KEY_Z)
	check(msg().begins_with("You used a Small Potion on Iron Man"), "potion message (got '%s')" % msg())
	await advance_until(["main"])
	check(st().fighter(0).hp > hp_before or st().fighter(0).hp < hp_before, "HP changed after the potion turn")
	check(int(st().bag.get("small_potion", 0)) == 2, "one Small Potion used")

	# YIELD -> confirm -> arena
	await key(KEY_DOWN)
	await key(KEY_RIGHT)
	await key(KEY_RIGHT)
	await key(KEY_Z)
	check(mode() == "confirm_quit", "YIELD asks to confirm")
	await key(KEY_DOWN)
	await key(KEY_Z)
	check(screen().name == "Arena", "YES goes back to the arena")

	# Two Blots: switch with TEAM
	var arena := screen()
	arena.set("encounter_id", "blot_pair")
	arena.call("_refresh")
	(arena.get("_start") as Button).grab_focus()
	await key(KEY_Z)
	await advance_until(["main"])
	await key(KEY_DOWN)
	await key(KEY_Z)
	check(mode() == "team", "TEAM opens the team list")
	await shot("08_team")
	await key(KEY_RIGHT)
	await key(KEY_Z)
	check(msg().begins_with("Come back, Iron Man! Go, Captain America!"), "switch message (got '%s')" % msg())
	await advance_until(["main"])
	check(st().fighter(0).def.id == "captain_america", "Captain America is now fighting")

	# Boss, keyboard only: always press Z (FIGHT -> first move, or first Humanmon when one is knocked out).
	await key(KEY_DOWN)
	await key(KEY_RIGHT)
	await key(KEY_RIGHT)
	await key(KEY_Z)
	await key(KEY_DOWN)
	await key(KEY_Z)
	arena = screen()
	arena.set("encounter_id", "boss")
	arena.call("_refresh")
	(arena.get("_start") as Button).grab_focus()
	await key(KEY_Z)
	var presses := 0
	var saw_gather := false
	var hp_mismatch := ""
	while mode() != "end" and presses < 1500:
		if mode() == "main":
			await frames(40)   # let the HP bar finish moving
			for side in 2:
				var f := st().fighter(side)
				var shown := ((screen().get("_info") as Array)[side]["num"] as Label).text
				if shown != "%d / %d" % [f.hp, f.max_hp] and hp_mismatch == "":
					hp_mismatch = "%s shows '%s' but has %d/%d" % [f.def.name, shown, f.hp, f.max_hp]
		if msg().contains("gathering power") and not saw_gather:
			saw_gather = true
			await shot("11_boss_gathering")
		await key(KEY_Z)
		presses += 1
	check(saw_gather, "boss shows 'gathering power'")
	check(hp_mismatch == "", "HP numbers on screen always match the battle (%s)" % hp_mismatch)
	check(st().result in ["victory", "defeat"], "boss battle reaches an end with only the Z key (%s after %d presses)" % [st().result, presses])

	# Help from the start screen
	main.call("show_launch")
	await frames(3)
	await key(KEY_DOWN)
	await key(KEY_Z)
	await shot("12_help")
	var hr: RichTextLabel = main.get("_help_rich")
	await key(KEY_DOWN)
	await key(KEY_S)
	await frames(2)
	check(hr != null and is_instance_valid(hr) and hr.get_v_scroll_bar().value > 0.0, "Down/S scroll the help text")
	await key(KEY_ESCAPE)
	check(main.get("_help") == null, "Esc closes the help")
