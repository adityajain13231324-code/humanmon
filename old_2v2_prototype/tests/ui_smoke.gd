extends Node
## Graphical smoke test: drives the REAL screens with simulated key presses (Z/Enter, Esc, Tab, L)
## and saves screenshots to docs/screenshots/ when a window exists. Exit code 1 on failure.
## Run windowed:  Godot.exe --path <project> res://tests/ui_smoke.tscn

var main: Control
var failures: Array[String] = []
var checks := 0
var headless := false


func _ready() -> void:
	headless = DisplayServer.get_name() == "headless"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/screenshots"))
	main = load("res://scenes/boot/main.tscn").instantiate()
	add_child(main)
	await run()
	print("UI SMOKE: %d checks, %d failures" % [checks, failures.size()])
	for f in failures:
		print("  FAIL: " + f)
	main.queue_free()
	await frames(3)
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
	await frames(3)
	if headless:
		return
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://docs/screenshots/%s.png" % name))


func screen() -> Control:
	return main.get("current")


func battle_mode() -> String:
	return str(screen().get("mode"))


func run() -> void:
	await frames(5)
	await shot("01_launch")
	await key(KEY_ENTER)                     # "Test Arena" has focus
	check(screen().name == "Arena", "Enter on launch opens the arena (got %s)" % screen().name)
	await shot("02_arena")
	await key(KEY_Z)                         # START BATTLE has focus; Z = confirm
	check(screen().name == "Battle", "Z on START opens a battle")
	var st: BattleState = screen().get("state")
	check(st != null and st.round_no == 1, "round 1 started")
	check(st.get_c("P1_iron_man").energy == 2, "UI battle: first planning Energy is 2")
	await shot("03_battle_planning")
	# Iron Man: first enabled move (Repulsor Blast) -> target L. Cap: Patriot Strike -> L.
	await key(KEY_Z)
	check(battle_mode() == "target", "choosing a single-target move asks for a target")
	await shot("04_target_select")
	await key(KEY_ESCAPE)
	check(battle_mode() == "action", "Esc goes back from target selection")
	await key(KEY_Z)
	await key(KEY_Z)
	check(battle_mode() == "action" and str(screen().get("editing_uid")) == "P2_captain_america", "after Iron Man, Cap is planned next")
	await key(KEY_Z)
	await key(KEY_Z)
	check(battle_mode() == "review", "both actions chosen -> review with full-plan preview")
	check(not (screen().get("preview") as Dictionary).is_empty(), "full-plan preview computed")
	var before := var_to_str(st.snapshot())
	await shot("05_review_forecast")
	check(var_to_str(st.snapshot()) == before, "showing forecasts did not change the battle state")
	# Confirm, then hammer confirm/skip: the round must resolve exactly once.
	await key(KEY_Z)
	for i in 6:
		await key(KEY_Z)
	var guard := 0
	while bool(screen().get("resolving")) and guard < 400:
		await frames(2)
		guard += 1
	check(st.round_no == 2 or st.result != "", "one confirm resolved exactly one round (round now %d)" % st.round_no)
	await shot("06_after_round1")
	await key(KEY_TAB)
	check(str(screen().get("_overlay_kind")) == "matchup", "Tab opens the Stone chart")
	await shot("07_matchup")
	await key(KEY_TAB)
	check(screen().get("_overlay") == null, "Tab closes the Stone chart")
	await key(KEY_L)
	check(str(screen().get("_overlay_kind")) == "log", "L opens the log")
	await shot("08_log")
	await key(KEY_X)
	check(screen().get("_overlay") == null, "X closes the log")
	# Play to the end by always taking the first enabled option.
	var presses := 0
	while st.result == "" and presses < 600:
		if bool(screen().get("resolving")):
			await key(KEY_Z)
			continue
		await key(KEY_Z)
		presses += 1
	while bool(screen().get("resolving")):
		await frames(2)
	check(st.result in ["victory", "defeat"], "battle reaches a result via keyboard only (%s after %d presses)" % [st.result, presses])
	check(battle_mode() == "finished", "finished screen shown")
	await shot("09_result")
	# Restart: a completely fresh state.
	await key(KEY_Z)                          # "Restart battle" is the first option
	var st2: BattleState = screen().get("state")
	check(st2 != st and st2.round_no == 1, "restart creates a fresh battle at round 1")
	var full := true
	for c in st2.combatants:
		if (c as Combatant).hp != (c as Combatant).def.hp:
			full = false
	check(full and st2.charge == 1, "restart resets HP and Charge (Full Gauntlet = 1)")
	# Esc on the first actor opens the menu; Back to Arena.
	await key(KEY_ESCAPE)
	check(str(screen().get("_overlay_kind")) == "menu", "Esc on the first planner opens the menu")
	await shot("10_menu")
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	await key(KEY_Z)
	check(screen().name == "Arena", "menu -> Back to Arena")
	# Boss fixture
	var arena := screen()
	arena.set("encounter_id", "boss_fixture")
	arena.call("_refresh")
	(arena.get("_start") as Button).grab_focus()
	await key(KEY_Z)
	var sb: BattleState = screen().get("state")
	check(sb != null and sb.intents.size() == 2, "boss fixture shows two intents")
	await shot("11_boss_fixture")
	# Help overlay from launch
	main.call("show_launch")
	await frames(3)
	await key(KEY_DOWN)
	await key(KEY_Z)
	await shot("12_help")
	var hr: RichTextLabel = main.get("_help_rich")
	await key(KEY_DOWN)
	await key(KEY_S)
	await frames(2)
	check(hr != null and is_instance_valid(hr) and hr.get_v_scroll_bar().value > 0.0, "Down/S scroll the help text with the keyboard")
	await key(KEY_ESCAPE)
	check(main.get("_help") == null, "Esc closes the help")
