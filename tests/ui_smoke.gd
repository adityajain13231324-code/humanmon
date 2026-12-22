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
	for file in _smoke_files():
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", SMOKE_SAVE)
	add_child(main)
	await run()
	print("UI SMOKE: %d checks, %d failures" % [checks, failures.size()])
	for f in failures:
		print("  FAIL: " + f)
	main.queue_free()
	await frames(3)
	for file in _smoke_files():
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	get_tree().quit(0 if failures.is_empty() else 1)


## The smoke save plus every slot it can spawn (manual slots, Previous Story, backups): leftovers from a
## killed run would add a "Load Game" button and shift the title menu.
func _smoke_files() -> Array:
	var out := [SMOKE_SAVE, SMOKE_SAVE + ".bak", SMOKE_SAVE + ".arena.cfg"]
	for id in range(1, StorySlots.MANUAL_COUNT + 1):
		out.append(SMOKE_SAVE + ".story-slot-%d.json" % id)
	out.append(SMOKE_SAVE + ".story-previous.json")
	for f in out.duplicate():
		if f.ends_with(".json") and f != SMOKE_SAVE:
			out.append(f + ".bak")
	return out


## The window opens wherever the real pointer is, and a mouse move over a gold menu button selects it, so the
## walkthrough would start on whichever button happened to sit under the cursor. The test drives keys only.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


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


## True while the battle screen (the one with a message label) is showing.
func _in_battle() -> bool:
	return screen() != null and screen().get("_msg") != null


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


## Presses Down on the start screen until the button with this text has focus (the list grows as features are
## added, so the walkthrough looks for its button instead of counting presses).
func down_to(text: String) -> void:
	for _i in 12:
		var f := main.get_viewport().gui_get_focus_owner()
		if f is Button and (f as Button).text == text:
			return
		await key(KEY_DOWN)


## On the battle screen's main ring, waits until the screen is ready for input, then moves the cursor with the arrow
## keys until `label` (FIGHT, GUARD, SPECIAL, TEAM, ITEMS, YIELD) has focus. Counting presses from wherever the cursor
## happened to be made this walkthrough fail now and then when the screen was slow to settle.
const RING := ["FIGHT", "GUARD", "SPECIAL", "TEAM", "ITEMS", "YIELD"]


func ring_to(label: String) -> void:
	for _i in 240:
		if mode() == "main" and not bool(screen().get("_busy")) and not bool(screen().get("_waiting")):
			break
		await frames(1)
	await frames(3)
	# the ring is two rows of three: FIGHT GUARD SPECIAL / TEAM ITEMS YIELD. Go to FIGHT, then across and down.
	var at := RING.find(label)
	await key(KEY_LEFT)
	await key(KEY_LEFT)
	var now := main.get_viewport().gui_get_focus_owner()
	if now is Button and RING.find((now as Button).text) >= 3:
		await key(KEY_UP)
	for _i in at % 3:
		await key(KEY_RIGHT)
	if at >= 3:
		await key(KEY_DOWN)
	var f := main.get_viewport().gui_get_focus_owner()
	check(f is Button and (f as Button).text == label, "the arrow keys reach %s on the battle ring" % label)


func run() -> void:
	# battle messages type out; the test reads each message whole, so the arena part uses instant text
	(main.get("settings") as Dictionary)["text_speed"] = "instant"
	# The default battle pace was halved (combat speed presets); this walkthrough checks the screens, not the pace
	# (combat_speed_regressions covers that), so it plays at 2x = the old normal speed its timings were written for.
	(main.get("settings") as Dictionary)["battle_speed"] = "2x"
	await shot("01_launch")
	check(main.get_viewport().gui_get_focus_owner() is Button and (main.get_viewport().gui_get_focus_owner() as Button).text == "Play Story", "the start screen focuses Play Story first")
	await down_to("Test Arena")
	await key(KEY_ENTER)
	check(screen().name == "Arena", "Down + Enter on the start screen opens the arena")
	var enc_desc: Label = screen().get("_enc_desc")
	var start_btn: Button = screen().get("_start")
	check(enc_desc.position.y + enc_desc.size.y <= start_btn.position.y, "Arena encounter text fits above Start Battle")
	await shot("02_arena")
	var level_choice: Button = screen().get("_level_choice")
	check(level_choice.text.contains("Lv 10"), "the fresh Arena starts at level 10")
	# This walkthrough still exercises the original level-one battle and level-up.
	level_choice.grab_focus()
	await key(KEY_LEFT)
	await key(KEY_LEFT)
	check(level_choice.text.contains("Lv 1  "), "Left twice selects the level-one walkthrough")
	start_btn.grab_focus()
	var lv_buttons := screen().find_children("*", "Button", true, false).filter(func(b): return (b as Button).text.contains("Lv1"))
	check(lv_buttons.size() >= 6, "arena shows each Humanmon's level (%d buttons with Lv1)" % lv_buttons.size())
	# A fresh Iron Man needs 7 XP for level 2 and 19 more for level 3, so this first win levels him up once.
	(main.get("progress") as Dictionary)["humanmons"]["iron_man"]["xp"] = 0
	await key(KEY_Z)                                   # START BATTLE is focused
	check(screen().name == "Battle", "Z on START BATTLE opens a battle")
	await frames(3)
	check(mode() == "message" and msg().contains("appears"), "battle opens with a message (got '%s')" % msg())
	var me_sprite: FighterSprite = (screen().get("_sprite") as Array)[0]["tex"]
	var foe_sprite: FighterSprite = (screen().get("_sprite") as Array)[1]["tex"]
	await shot("03_battle_start")
	check(me_sprite.visible and me_sprite.has_sheet(), "Iron Man is drawn from his sprite sheet")
	check(foe_sprite.visible and foe_sprite.has_sheet() and foe_sprite.flip_h, "Smudge Blot is drawn from its sheet, facing left")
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
	check(str((screen().get("_move_head") as Dictionary).get("uses", "")) == "15/15", "Laser shows its uses 15/15 (the card's pips, Dec 21 2026 simpler move cards)")
	var laser_card: Button = main.get_viewport().gui_get_focus_owner() as Button
	check(laser_card != null and is_equal_approx(float(laser_card.get_meta("uses_k", -1.0)), 1.0), "the Laser card draws its uses as full pips")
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
	var animation_deadline := Time.get_ticks_msec() + 2000
	while not info.visible and me_sprite.anim != "idle" and Time.get_ticks_msec() < animation_deadline:
		await frames(1)
	check(info.visible and info.text.contains("It's super effective!"), "effectiveness appears on the same attack beat")
	check(info.visible and info.text.contains("took ") and info.text.contains(" damage"), "damage appears without a separate confirm")
	await shot("06b_damage_message")
	while me_sprite.anim != "idle" and Time.get_ticks_msec() < animation_deadline:
		await frames(1)
	check(me_sprite.anim == "idle", "after the attack Iron Man is back to idle")
	var saw_level := false
	var box_pages := {}
	var guard := 0
	while mode() != "end" and guard < 200:
		if msg() == "Iron Man grew to level 2!" and not saw_level:
			saw_level = true
			await shot("07a_level_up")
		var box: Dictionary = screen().get("_stat_box")
		if not box.is_empty() and not box_pages.has(box["page"]):
			box_pages[box["page"]] = box.duplicate(true)
			await shot("07b_level_stats_gains" if box["page"] == 1 else "07c_level_stats_totals")
		await key(KEY_Z)
		guard += 1
	check(st().result == "victory", "First Fight is won by pressing Z (FIGHT, Laser)")
	var lines: Array = screen().get("log_lines")
	var xp_line := "Your team got %d XP!" % Progression.xp_for_win(st())
	check(lines.any(func(l): return str(l).begins_with(xp_line)), "after the win: '%s' (%s)" % [xp_line, str(lines.filter(func(l): return str(l).contains("XP")))])
	check(saw_level, "after the win: 'Iron Man grew to level 2!'")
	check((main.get("sfx_log") as Array).has("jingle:level_jingle"), "the level-up fanfare played")
	check(box_pages.has(1) and box_pages.has(2), "the FireRed stat box showed the gains, then the totals (%s)" % str(box_pages.keys()))
	if box_pages.has(1):
		check(box_pages[1]["name"] == "Iron Man" and int(box_pages[1]["after"]["HP"]) > int(box_pages[1]["before"]["HP"]), "the stat box shows Iron Man's HP going up")
		eq_check(st().fighter(0).max_hp, int(box_pages[1]["after"]["HP"]), "the HP bar grows to the new max HP, as in FireRed")
		eq_check((screen().get("_info")[0]["level"] as Label).text, "Lv2", "the card shows the new level")
	eq_check(Progression.level_of(main.get("progress"), "iron_man"), 2, "Iron Man is level 2 in the save")
	check(FileAccess.file_exists(SMOKE_SAVE) and FileAccess.get_file_as_string(SMOKE_SAVE).contains("\"level\": 2"), "the save file was written")
	var log: Array = main.get("sfx_log")
	for snd in ["send_out", "laser", "hit_super", "faint", "victory", "menu_select", "menu_move"]:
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
	await ring_to("GUARD")
	await key(KEY_Z)
	check(mode() == "guard", "GUARD opens the guard menu")
	var gb: Array = []
	for b in (screen().get("_menu_area") as Control).get_children():
		if b is Button:
			gb.append([(b as Button).text, (b as Button).disabled])
	eq_check(gb, [["BLOCK", false], ["DODGE  Lv8", true], ["COUNTER  Lv15", true], ["Back (Esc)", false]], "guard menu: Block open, Dodge and Counter locked")
	check((screen().get("_side_info") as RichTextLabel).text.to_lower().contains("half"), "Block's info explains it")
	var gi: RichTextLabel = screen().get("_side_info")
	check(gi.visible and gi.size.x >= 90 and gi.size.y >= 40, "the guard info box is visible (size %s)" % str(gi.size))
	await shot("16_guard_menu")
	await key(KEY_ESCAPE)
	check(mode() == "main", "Esc leaves the guard menu")

	# SPECIAL -> TRANSFORM
	await ring_to("SPECIAL")
	await key(KEY_Z)
	check(mode() == "special", "SPECIAL opens the special menu")
	check((screen().get("_side_info") as RichTextLabel).text.contains("War Machine Armor"), "Transform info names the new form")
	await shot("13_special_menu")
	await key(KEY_Z)
	check(mode() == "transform_fight", "TRANSFORM asks which move the new form strikes with (got %s)" % mode())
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
	await ring_to("ITEMS")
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
	await ring_to("YIELD")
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
	await ring_to("TEAM")
	await key(KEY_Z)
	check(mode() == "team", "TEAM opens the team list")
	await shot("08_team")
	await key(KEY_RIGHT)
	await key(KEY_Z)
	check(msg().begins_with("Come back, Iron Man! Go, Captain America!"), "switch message (got '%s')" % msg())
	await advance_until(["main"])
	check(st().fighter(0).def.id == "captain_america", "Captain America is now fighting")

	# Boss, keyboard only: always press Z (FIGHT -> first move, or first Humanmon when one is knocked out).
	await ring_to("YIELD")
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
	var boss_lines: Array = screen().get("log_lines")
	check(saw_gather or boss_lines.any(func(l): return str(l).contains("gathering power")) or st().turn < 3, "boss shows 'gathering power' (turn %d)" % st().turn)
	check(hp_mismatch == "", "HP numbers on screen always match the battle (%s)" % hp_mismatch)
	check(st().result in ["victory", "defeat"], "boss battle reaches an end with only the Z key (%s after %d presses)" % [st().result, presses])

	# Help from the start screen
	main.call("show_launch")
	await frames(3)
	await down_to("Controls & Help")
	await key(KEY_Z)
	await shot("12_help")
	var hr: RichTextLabel = main.get("_help_rich")
	await key(KEY_DOWN)
	await key(KEY_S)
	await frames(2)
	check(hr != null and is_instance_valid(hr) and hr.get_v_scroll_bar().value > 0.0, "Down/S scroll the help text")
	await key(KEY_ESCAPE)
	check(main.get("_help") == null, "Esc closes the help")
	# OPTIONS screen: rows of settings, changed with the keys
	main.call("show_launch")
	await frames(3)
	await down_to("Options")
	await key(KEY_Z)
	await frames(2)
	var opts: Variant = main.get("_options_box")
	check(opts is SettingsScreen, "Options opens the OPTIONS screen")
	if opts is SettingsScreen:
		var ss := opts as SettingsScreen
		eq_check(str(SettingsScreen.ROWS[ss.index][0]), "music", "the first row is Music")
		var cues: Array = main.get("sfx_log")
		var mark := cues.size()
		var title_track: String = main.get("music_now")
		await key(KEY_Z)
		eq_check(cues.slice(mark), ["toggle_off"], "turning music off plays only the toggle cue")
		check(not bool(main.get("settings")["music"]), "Music can be turned off")
		await shot("12b_options")
		await key(KEY_Z)
		check(bool(main.get("settings")["music"]), "...and back on")
		eq_check(main.get("music_now"), title_track, "enabling music resumes the current track")
		await key(KEY_DOWN)
		var vol := int(main.get("settings")["music_vol"])
		mark = cues.size()
		await key(KEY_LEFT)
		eq_check(cues.slice(mark), ["slider_tick"], "changing music volume plays only the slider cue")
		eq_check(int(main.get("settings")["music_vol"]), roundi((roundi(vol * 0.3) - 1) * 100.0 / 30.0), "Left turns the music volume down one of 30 steps")
		await key(KEY_RIGHT)
		await key(KEY_UP)
		await key(KEY_UP)
		check(bool(ss.get("_tabs_focused")), "Up from the first setting reaches the tabs")
		await key(KEY_UP)
		eq_check(str(SettingsScreen.ROWS[ss.index][2]), "back", "Up from the tab row wraps to Back")
		await key(KEY_ESCAPE)
		await frames(2)
	check(main.get("_options_box") == null, "Esc closes OPTIONS")
	var opt_focus := main.get_viewport().gui_get_focus_owner()
	check(opt_focus is Button and (opt_focus as Button).text == "Options", "...and goes back to its button")

	await neon_theme()
	(main.get("settings") as Dictionary)["text_speed"] = "normal"
	await story_mode()


## OPTIONS -> Battle look: the Neon Ring theme (commands on a ring, glass panels). Gold stays the default.
func neon_theme() -> void:
	var found := false
	for row in SettingsScreen.ROWS:
		if str(row[0]) == "battle_theme":
			found = true
	check(found, "OPTIONS has a Battle look row")
	eq_check(str((main.get("settings") as Dictionary).get("battle_theme", "")), "classic", "the Gold look is the default")
	(main.get("settings") as Dictionary)["battle_theme"] = "neon"
	main.call("start_battle", ["iron_man", "spider_man"], "boss")
	await frames(3)
	check(screen().name == "Battle" and bool(screen().get("_neon")), "a battle opens in the Neon look")
	await advance_until(["main"])
	check(mode() == "main", "Neon: the command ring appears")
	await frames(20)
	await shot("17_neon_ring")
	var f := main.get_viewport().gui_get_focus_owner()
	check(f is Button and (f as Button).text == "FIGHT", "FIGHT sits at the top of the ring and is picked first")
	await key(KEY_RIGHT)
	await key(KEY_DOWN)
	f = main.get_viewport().gui_get_focus_owner()
	check(f is Button and (f as Button).text == "ITEMS", "Right then Down goes round the ring to ITEMS")
	await key(KEY_Z)
	check(mode() == "items", "ITEMS opens from the ring")
	await shot("17b_neon_items")
	await key(KEY_ESCAPE)
	await frames(3)
	check(mode() == "main", "Esc goes back to the ring")
	f = main.get_viewport().gui_get_focus_owner()
	if f is Button and (f as Button).text != "FIGHT":
		for i in 4:
			await key(KEY_UP)
	await key(KEY_Z)
	check(mode() == "fight", "FIGHT opens the moves in the Neon look")
	await shot("17c_neon_fight")
	(main.get("settings") as Dictionary)["battle_theme"] = "classic"
	main.call("show_launch")
	await frames(3)


# ================================================================== Story Mode (M4)

func ow() -> OverworldScreen:
	return screen() as OverworldScreen


func dialog_text() -> String:
	var d: DialogueBox = screen().get("dialog")
	if d == null or not d.active or not (d.get("_panel") as Control).visible:
		return ""
	return (d.get("_label") as Label).text


## Presses Z until the overworld is free to walk again (no dialogue, no scripted moment).
func finish_talking(cap: int = 80) -> void:
	var n := 0
	await frames(3)
	while ow() != null and (ow().busy or ow().dialog.active) and n < cap:
		await key(KEY_Z)
		await frames(4)
		n += 1


func others_cells() -> Dictionary:
	var out := {}
	for a in ow().npcs.values() + ow().blots.values() + ow().wilds.values():
		out[(a as Actor).cell] = true
	return out


## One tile in a direction (a single tap walks straight away, even when facing another way).
func step_dir(dir: String) -> void:
	var codes := {"up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT}
	await key(codes[dir])
	var n := 0
	while ow() != null and ow().player.moving and n < 120:
		await frames(1)
		n += 1


## Walks to a tile, re-planning around people who move. Returns true when there.
func walk_to(target: Vector2i, cap: int = 300) -> bool:
	for i in cap:
		if ow() == null:
			return false
		if ow().player.cell == target:
			return true
		var path := ow().map.find_path(ow().player.cell, target, others_cells())
		if path.is_empty():
			await frames(10)
			continue
		await step_dir(TownMap.dir_name(path[0] - ow().player.cell))
	return ow() != null and ow().player.cell == target


## Takes one step through a door or over a doormat and waits for the next map to finish fading in.
func go_through(dir: String, map_id: String) -> bool:
	await step_dir(dir)
	var n := 0
	while n < 200 and not (ow() != null and ow().map.id == map_id and not ow().busy):
		await frames(2)
		n += 1
	return ow() != null and ow().map.id == map_id


func story_mode() -> void:
	main.set("wild_spawns", false)   # no random wild Humanmon may wander into the scripted walks
	main.call("show_launch")
	await frames(3)
	var focus := main.get_viewport().gui_get_focus_owner()
	check(focus is Button and (focus as Button).text == "Play Story", "no story yet: the first button is Play Story")
	await key(KEY_ENTER)
	check(screen() is StoryIntro, "Story Mode opens the name screen")
	await shot("story_01_name_entry")
	var edit: LineEdit = screen().get("_name_edit")
	check(edit != null and edit.text == Story.DEFAULT_NAME and edit.has_focus(), "name box starts with Max and is ready to type")
	edit.text = "Ava"
	await key(KEY_ENTER)
	await frames(5)
	check(bool(screen().get("_in_cutscene")), "Enter on the name starts the story at once, with no extra name check")
	# Watch the whole cutscene, pressing Z through the lines, and grab a picture of each scene.
	var wanted := {"superheroes were real": "story_04_cutscene_wish", "shooting star": "story_05_cutscene_star",
		"Six lights": "story_06_cutscene_split", "crazy dream": "story_07_cutscene_morning", "golden gauntlet": "story_08_cutscene_gauntlet", "Are you up": "story_09_cutscene_mom"}
	var seen := {}
	var n := 0
	while screen() is StoryIntro and n < 900:
		var t := dialog_text()
		for k in wanted:
			if t.contains(k) and not seen.has(k):
				seen[k] = true
				await frames(50)
				await shot(wanted[k])
		# re-check: the town can take over during a screenshot, and a stray Z would skip its first thought
		if t != "" and screen() is StoryIntro:
			await key(KEY_Z)
		await frames(6)
		n += 1
	eq_check(seen.size(), wanted.size(), "every cutscene scene was shown (%s; %d loops, now on %s)" % [str(seen.keys()), n, str(screen().name if screen() != null else "none")])
	check(screen() is OverworldScreen, "after the cutscene: the town map")
	var story: Dictionary = (main.get("progress") as Dictionary).get("story", {})
	eq_check(str(story.get("name", "")), "Ava", "the story remembers the name")
	check(Story.has(story, "intro_done"), "intro_done flag is set")
	await frames(30)
	check(dialog_text().contains("shooting star"), "the town starts with a thought about last night (%s)" % dialog_text())
	await finish_talking()
	eq_check(ow().player.cell, Vector2i(Story.HOME[0], Story.HOME[1]), "you start in front of your house")
	await shot("story_10_town_start")
	# Walk to Mom and talk
	var mom: Actor = ow().npcs["mom"]
	check(await walk_to(mom.cell + Vector2i(-1, 0)), "you can walk up to Mom")
	await step_dir("right")
	await key(KEY_Z)
	await frames(20)
	check(dialog_text().contains("sleepyhead"), "Mom talks (%s)" % dialog_text())
	eq_check(mom.facing, "left", "Mom turns to face you")
	await shot("story_11_talk_mom")
	await finish_talking()
	check(Story.has(story, "met_mom"), "talking to Mom sets met_mom")
	# The gate is closed without a partner
	var ranger: Actor = ow().npcs["ranger"]
	eq_check(ranger.cell, Vector2i(29, 12), "Ranger Kim blocks the meadow gate")
	# Into Professor Hale's lab (the double door at the east end of Upper Street)
	check(not ow().npcs.has("hale"), "Professor Hale isn't standing outside any more")
	check(await walk_to(Vector2i(43, 19)), "you can walk up to the lab door")
	check(await go_through("up", "lab"), "walking into the lab door takes you inside")
	eq_check(ow().player.cell, Vector2i(7, 10), "you arrive just inside the lab door")
	check(main.sfx_log.has("door"), "the door makes a sound")
	await frames(20)
	await shot("story_11b_lab_inside")
	var hale: Actor = ow().npcs["hale"]
	check(await walk_to(hale.cell + Vector2i(0, 3)), "you can walk up to the Stones table in front of Professor Hale")
	await step_dir("up")
	await key(KEY_Z)
	var waited := 0
	while not ow().picker_open and waited < 60:
		await key(KEY_Z)
		await frames(4)
		waited += 1
	check(ow().picker_open, "Professor Hale shows the three starters")
	await shot("story_12_starter_pick")
	await key(KEY_RIGHT)
	await key(KEY_LEFT)
	await key(KEY_Z)                     # Iron Man
	await frames(10)
	check(dialog_text().contains("Iron Man"), "the game asks to confirm Iron Man (%s)" % dialog_text())
	await key(KEY_Z)                     # YES
	waited = 0
	while not dialog_text().contains("appeared") and waited < 40:
		await frames(10)
		waited += 1
	await frames(30)
	await shot("story_13_starter_reveal")
	await finish_talking()
	eq_check(story.get("party", []), ["iron_man"], "Iron Man joined the team")
	eq_check(Progression.level_of(story, "iron_man"), 5, "at level 5")
	# Back outside over the doormat
	check(await walk_to(Vector2i(7, 10)), "you can walk back to the lab door")
	check(await go_through("down", "hopewell_town"), "the doormat takes you back outside")
	eq_check(ow().player.cell, Vector2i(43, 19), "you come out in front of the lab")
	ranger = ow().npcs["ranger"]
	eq_check(ranger.cell, Vector2i(28, 13), "Ranger Kim steps aside from the gate")
	# Into the meadow: find a Blot and battle it
	var blot: Actor = ow().blots["blot_1"]
	var tries := 0
	while screen() is OverworldScreen and tries < 400:
		tries += 1
		if ow().busy:
			await frames(5)
			continue
		var b: Actor = ow().blots.get("blot_1", blot)
		var d := b.cell - ow().player.cell
		if absi(d.x) + absi(d.y) == 1:
			await step_dir(TownMap.dir_name(d))
			continue
		var best: Array[Vector2i] = []
		for nb in [b.cell + Vector2i(0, 1), b.cell + Vector2i(1, 0), b.cell + Vector2i(-1, 0), b.cell + Vector2i(0, -1)]:
			if ow().map.is_blocked(nb):
				continue
			var path := ow().map.find_path(ow().player.cell, nb, others_cells())
			if not path.is_empty() and (best.is_empty() or path.size() < best.size()):
				best = path
		if best.is_empty():
			await frames(10)
			continue
		await step_dir(TownMap.dir_name(best[0] - ow().player.cell))
	await frames(60)
	check(screen().name == "Battle" or bool(screen().get("story")), "walking into a Blot starts a battle")
	check(bool(screen().get("story")), "it is a Story Mode battle")
	await shot("story_14_story_battle")
	var presses := 0
	while str(screen().get("mode")) != "end" and presses < 300:
		await key(KEY_Z)
		presses += 1
	eq_check(str(screen().get("mode")), "end", "the Blot battle ends")
	eq_check(str((screen().get("state") as BattleState).result), "victory", "Iron Man (Lv5) beats the Blot")
	await shot("story_15_story_battle_end")
	await key(KEY_Z)                     # Continue
	await frames(30)
	check(screen() is OverworldScreen, "Continue goes back to the town")
	check((main.get("story_session")["beaten"] as Array).size() == 1, "the beaten Blot is remembered")
	check(int(story["humanmons"]["iron_man"]["xp"]) > 0 or Progression.level_of(story, "iron_man") > 5, "Iron Man got story XP")
	await finish_talking()
	check(Story.has(story, "first_win"), "first win message shown")
	check((story.get("hp", {}) as Dictionary).has("iron_man"), "Iron Man's HP after the battle is remembered")
	await wild_catch(story)
	# Humanmon Center: the nurse heals the team (the other Blots are sent away so the walk stays calm)
	for b in ow().blots.values():
		(b as Actor).queue_free()
	ow().blots.clear()
	check(await walk_to(Vector2i(17, 29)), "you can walk to the Humanmon Center")
	check(await go_through("up", "center"), "the Center door takes you inside")
	var nurse: Actor = ow().npcs["nurse"]
	check(await walk_to(nurse.cell + Vector2i(0, 2)), "you can walk up to the Center counter")
	await step_dir("up")
	await key(KEY_Z)
	var w2 := 0
	while not dialog_text().contains("restore your Humanmon?") and w2 < 30:
		await key(KEY_Z)
		await frames(6)
		w2 += 1
	check(dialog_text().contains("restore your Humanmon?"), "the nurse talks across the counter and offers to heal")
	await shot("story_15b_center_heal")
	await key(KEY_Z)                     # YES
	await finish_talking()
	check(not story.has("hp"), "the nurse heals the team to full")
	check(main.sfx_log.has("heal"), "healing plays the heal sound")
	await gemini_rooms(story)
	# Menu: TEAM, then back to the title
	await key(KEY_ESCAPE)
	await frames(10)
	check(ow().menu != null and ow().menu.page == "main", "Esc opens the menu")
	await shot("story_16_menu")
	await key(KEY_Z)                     # TEAM
	await frames(20)
	check(ow().menu != null and ow().menu.page == "team" and (ow().menu.get("_sprites") as Array).size() == 1, "TEAM shows Iron Man's card with his sprite")
	await shot("story_17_menu_team")
	await key(KEY_ESCAPE)
	await frames(3)
	check(ow().menu != null and ow().menu.page == "main", "Esc goes back to the menu list")
	var where: Vector2i = ow().player.cell
	for i in PauseMenu.ITEMS.find("TITLE"):
		await key(KEY_DOWN)
	await key(KEY_Z)                     # TITLE
	await frames(3)
	check(ow().menu.page == "confirm_title", "TITLE asks first")
	await key(KEY_LEFT)                  # YES
	await key(KEY_Z)
	await frames(10)
	focus = main.get_viewport().gui_get_focus_owner()
	check(focus is Button and (focus as Button).text == "Continue Story", "with a story saved, the title offers Continue Story")
	await shot("story_18_launch_with_story")
	var saved := SaveGame.load_file(SMOKE_SAVE, main.get("content"))
	check((saved["progress"] as Dictionary).has("story"), "the story is in the save file")
	await key(KEY_ENTER)
	await frames(30)
	check(screen() is OverworldScreen and ow().player.cell == where, "Continue Story puts you back where you were")


# ================================================================== wild Humanmons + Infinity Stones

## A seed where the Soul Stone misses on turn 1 (and Iron Man survives) and the Space Stone catches on turn 2.
func _catch_seed(story: Dictionary, wild: String, level: int) -> int:
	var content: ContentDB = main.get("content")
	var party: Array = story.get("party", [])
	for sd in range(1, 5000):
		var o := Progression.battle_options(story, party)
		o["bag"] = (story.get("bag", {}) as Dictionary).duplicate()
		o["enemy_level"] = level
		o["hp"] = (story.get("hp", {}) as Dictionary).duplicate()
		o["wild"] = wild
		o["stones"] = Story.stones(story)
		o["seed"] = sd
		var s: BattleState = BattleEngine.create_battle(content, party, "wild", o)["state"]
		BattleEngine.take_turn(s, {"kind": "catch", "stone": "soul"})
		if s.result != "" or not s.fighter(0).alive():
			continue
		if BattleEngine.catch_roll(s, "space") < BattleEngine.catch_chance(s, "space"):
			return sd
	return -1


func wild_catch(story: Dictionary) -> void:
	check(Story.has(story, "stones"), "the starter comes with the six Infinity Stones")
	eq_check(Story.stones(story).size(), 6, "six Stones")
	# a wild Spider-Man in the grass next to you
	var spot := Vector2i(-1, -1)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c: Vector2i = ow().player.cell + d
		if ow().map.is_tall_grass(c) and not ow().map.is_blocked(c) and ow()._occupant(c) == null:
			spot = c
			break
	check(spot.x >= 0, "there's tall grass next to the player for the wild test")
	if spot.x < 0:
		return
	var sm: Actor = ow().spawn_wild_at("spider_man", spot, 3)
	check(sm != null and sm.kind == "wild", "a wild Spider-Man stands in the grass")
	await frames(20)
	await shot("story_13b_wild_in_grass")
	var seed := _catch_seed(story, "spider_man", 3)
	check(seed > 0, "found a seed for the catch test (%d)" % seed)
	main.set("wild_seed", seed)
	await step_dir(TownMap.dir_name(spot - ow().player.cell))
	var n := 0
	while n < 200 and not (screen() != null and screen().name == "Battle"):
		await frames(2)
		n += 1
	check(screen() != null and screen().name == "Battle", "walking into a wild Humanmon starts a battle")
	await frames(5)
	check(st().wild == "spider_man", "it's a wild battle against Spider-Man")
	await advance_until(["main"])
	check(mode() == "main", "the wild battle reaches the action menu")
	await shot("story_13c_wild_battle")
	# ITEMS -> Infinity Stones -> Soul (misses)
	await key(KEY_DOWN)
	await key(KEY_RIGHT)
	await key(KEY_Z)
	check(mode() == "stones" and bool(screen().get("_bag_open")), "ITEMS opens the bag on its STONES pocket in a wild battle")
	await shot("story_13d_stones")
	var f := main.get_viewport().gui_get_focus_owner()
	check(f is Button and str((f as Button).get_meta("stone", "")) == "soul", "the Soul Stone is first")
	var info: RichTextLabel = screen().get("_side_info")
	check(info.text.contains("Catch odds"), "the Stone shows rough catch odds")
	await key(KEY_Z)
	var saw_escape := false
	var m := 0
	while mode() != "main" and m < 240:
		if msg().contains("broke free") or msg().contains("almost") or msg().contains("looked like"):
			saw_escape = true
		if float(screen().get("_auto_advance_left")) >= 0.0:
			await frames(1)
		else:
			await key(KEY_Z)
		m += 1
	check(saw_escape, "the first throw breaks free")
	check(st().stones_used.has("soul"), "the Soul Stone is recharging")
	check(mode() == "main", "the failed catch and enemy response return to the command menu")
	if mode() != "main":
		return
	# ITEMS (the bag opens on STONES) -> Space (catches)
	await key(KEY_DOWN)
	await key(KEY_RIGHT)
	await key(KEY_Z)
	var soul_btn: Button = null
	var space_btn: Button = null
	for b in (screen().get("_menu_area") as Control).get_children():
		if b is Button and str((b as Button).get_meta("stone", "")) == "soul":
			soul_btn = b
		if b is Button and str((b as Button).get_meta("stone", "")) == "space":
			space_btn = b
	check(soul_btn != null and soul_btn.disabled, "a used Stone can't be picked again this battle")
	check(space_btn != null and not space_btn.disabled, "the Space Stone is ready")
	if space_btn == null or space_btn.disabled:
		return
	space_btn.grab_focus()
	await frames(2)
	await key(KEY_Z)
	var saw_shakes := 0
	var saw_quote := false
	m = 0
	var last_msg := ""
	while _in_battle() and mode() != "end" and m < 240:
		var now := msg()
		if now != last_msg:
			last_msg = now
			if now.begins_with("..."):
				saw_shakes += 1
			if now.begins_with("Spider-Man:"):
				saw_quote = true
			if now.contains("Gotcha"):
				await shot("story_13e_caught")
		# Wait out auto-advancing lines (like the first throw) so a key never skips past the end screen.
		if float(screen().get("_auto_advance_left")) >= 0.0:
			await frames(1)
		else:
			await key(KEY_Z)
		m += 1
	check(_in_battle(), "the battle stays open until its end screen")
	if not _in_battle():
		return
	eq_check(st().result, "caught", "the Space Stone catches Spider-Man")
	check(saw_shakes >= 1, "the Stone shakes before the catch")
	check(saw_quote, "Spider-Man says something when caught")
	await frames(20)                     # the end screen ignores presses for a moment
	await key(KEY_Z)                     # Continue
	await frames(30)
	check(screen() is OverworldScreen, "back to town after the catch")
	check((story.get("party", []) as Array).has("spider_man"), "Spider-Man joined the team")
	eq_check(Progression.level_of(story, "spider_man"), 3, "Spider-Man keeps his level")
	check(not ow().wilds.has(sm.actor_id) if is_instance_valid(sm) else true, "the caught Humanmon is gone from the grass")
	await finish_talking()
	main.set("wild_seed", 0)


# ================================================================== Gemini rooms + smooth walking

func gemini_rooms(story: Dictionary) -> void:
	var back_map := str(story.get("map", ""))
	var back_pos: Array = (story.get("pos", [0, 0]) as Array).duplicate()
	var back_face := str(story.get("facing", "down"))
	for id in ["cafe", "comics", "library", "school", "town_hall", "neighbor_house", "bedroom", "mart"]:
		var m := TownMap.load_file("res://data/maps/%s.json" % id)
		var sp := m.spawn("entrance")
		story["map"] = id
		story["pos"] = [int(sp[0]), int(sp[1])]
		story["facing"] = str(sp[2])
		main.call("show_overworld")
		await frames(25)
		check(screen() is OverworldScreen and ow().map.id == id, "the %s room opens" % id)
		await shot("story_19_room_" + id)
		if id == "cafe":
			# Rosa stands at the end of the counter: you can talk to her across it from where the case ends
			check(await walk_to(Vector2i(9, 4)), "you can walk up to the cafe counter")
			await step_dir("right")
			await key(KEY_Z)
			await frames(20)
			var said := dialog_text()
			check(said.contains("star") or said.contains("Humanmon"), "talking across the counter reaches Rosa the barista (%s)" % said)
			await finish_talking()
	# smooth walking: hold left across the Town Hall; the walk never stops between tiles
	story["map"] = "town_hall"
	story["pos"] = [8, 8]
	story["facing"] = "left"
	main.call("show_overworld")
	await frames(20)
	for _i in 240:   # a door fade or a line said on arrival can still be running: the walk starts once it's done
		if not ow().busy and not ow().player.moving:
			break
		await frames(1)
	var start: Vector2i = ow().player.cell
	Input.action_press("ui_left")
	var gaps := 0
	var started := false
	for i in 50:
		await get_tree().process_frame
		if ow().player.moving:
			started = true
		elif started and ow().player.cell.x > 2:
			gaps += 1
	Input.action_release("ui_left")
	await frames(30)
	check(start.x - ow().player.cell.x >= 3, "holding a direction walks several tiles (%d)" % (start.x - ow().player.cell.x))
	eq_check(gaps, 0, "walking doesn't pause between tiles")
	check(ow().player.position == ow().player.position.round(), "the player stands on whole pixels")
	story["map"] = back_map
	story["pos"] = back_pos
	story["facing"] = back_face
	main.call("show_overworld")
	await frames(20)
	await finish_talking()
	var w := 0
	while w < 200 and (ow().busy or ow().player.moving or ow().dialog.active):
		await frames(2)
		w += 1
	await frames(10)
