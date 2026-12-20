extends SceneTree
## Plays a hero's new normal moves (and its Transform) in a real battle, for recording and checking by eye.
## xvfb-run -a godot --path . --write-movie /tmp/x.avi --fixed-fps 30 -s tools/new_moves_capture.gd -- HERO [MOVE ...] [transform] [lesson]
##   HERO: hero id. MOVE: move ids to play in order (default: the hero's two new moves).
##   transform: transform first. lesson: start Jun's first fight with the Transform lesson (Lv 6).
##   dummy: fight the training dummy (it never hits back). Prints "MARK start|end <what> <frame>" lines.

const BATTLE := preload("res://scenes/battle/battle.tscn")


class FixtureMain extends Node:
	var content := ContentDB.load_default()
	var progress := {"story": {}}
	var settings := {"battle_theme": "classic", "text_speed": "fast", "reduced_motion": false, "battle_speed": "1x"}

	func sfx(_n: String) -> void:
		pass

	func sfx_pitched(_n: String, _p: float) -> void:
		pass

	func music(_n: String, _f := 0.0) -> void:
		pass


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var hero := args[0] if args.size() > 0 else "goku"
	var proxy := FixtureMain.new()
	root.add_child(proxy)
	var lesson := args.has("lesson")
	var moves: Array = []
	for a in args.slice(1):
		if not a in ["transform", "lesson", "dummy"]:
			moves.append(a)
	if moves.is_empty() and not lesson and not args.has("transform"):
		for row in proxy.content.hero_new_moves.get(hero, []):
			moves.append(str(row[0]))
	var b := BATTLE.instantiate() as Control
	b.set("main", proxy)
	b.set("party_ids", [hero])
	var o := {"levels": {hero: 30}, "enemy_level": 24, "story": true, "seed": 3, "specials": ["transform"]}
	var enc := "clock_warden"
	if args.has("dummy"):
		o = {"training": true}   # the training dummy: it never hits back, so each move plays alone
	if lesson:
		enc = "rival_jun_1_vs_%s" % hero
		o = {"levels": {hero: 6}, "enemy_level": 6, "story": true, "seed": 3, "specials": ["transform"], "tutorial": "transform"}
	b.set("encounter_id", enc)
	b.set("options", o)
	b.set("story", true)
	proxy.add_child(b)
	await _settle(b, 20000)
	for i in 20:
		await process_frame
	if lesson:
		# show the coaching: SPECIAL, then TRANSFORM, then the power-up and the tips
		print("MARK start lesson ", 1)
		for i in 45:
			await process_frame
		b.call("_show_special")
		for i in 45:
			await process_frame
		b.call("_do_action", {"kind": "transform"})
		await _settle(b, 30000)
		for i in 30:
			await process_frame
		print("MARK end lesson ", Engine.get_process_frames())
	elif args.has("transform"):
		print("MARK start transform ", Engine.get_process_frames())
		b.call("_do_action", {"kind": "transform"})
		await _settle(b, 30000)
		print("MARK end transform ", Engine.get_process_frames())
	for mid in moves:
		var st: BattleState = b.get("state")
		if st.result != "":
			break
		st.fighter(0).hp = st.fighter(0).max_hp
		st.fighter(1).hp = st.fighter(1).max_hp
		print("MARK start ", mid, " ", Engine.get_process_frames())
		b.call("_do_action", {"kind": "move", "move": mid})
		await _settle(b, 30000)
		for i in 10:
			await process_frame
		print("MARK end ", mid, " ", Engine.get_process_frames())
	for i in 20:
		await process_frame
	quit()


func _settle(b: Control, ms: int) -> void:
	var deadline := Time.get_ticks_msec() + ms
	await process_frame
	while Time.get_ticks_msec() < deadline:
		var m := str(b.get("mode"))
		if not b.get("_busy") and (m == "main" or m == "end" or m == "replace"):
			return
		if not b.get("_typing") and int(b.get("_attack_side")) < 0 and bool(b.get("_waiting")):
			b.call("_do_advance")
		await process_frame
