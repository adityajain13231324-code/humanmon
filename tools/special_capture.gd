extends SceneTree
## Plays one hero's SPECIAL MOVE in a real battle, for recording and checking by eye.
## xvfb-run -a godot --path . --write-movie /tmp/x.avi --fixed-fps 30 -s tools/special_capture.gd -- HERO N [quick]
##   HERO: hero id (goku); N: 1, 2 or 3 (which special); quick: Reduced Motion on.

const BATTLE := preload("res://scenes/battle/battle.tscn")


class FixtureMain extends Node:
	var content := ContentDB.load_default()
	var progress := {"story": {}}
	var settings := {"battle_theme": "classic", "text_speed": "fast", "reduced_motion": false, "battle_speed": "2x"}

	## Plays the game's sounds into the recording (each on its own player, so they overlap like in the game).
	func sfx(n: String) -> void:
		sfx_pitched(n, 1.0)

	func sfx_pitched(n: String, p: float) -> void:
		var path := "res://assets/sfx/%s.wav" % n
		if n.begins_with("sp_"):
			path = "res://assets/sfx/special/%s.wav" % n
		elif n.begins_with("storm_"):
			path = "res://assets/sfx/storm/%s.wav" % n
		if not ResourceLoader.exists(path):
			return
		var a := AudioStreamPlayer.new()
		a.stream = load(path)
		a.pitch_scale = p
		a.volume_db = -4.0
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free)

	func music(_n: String, _f := 0.0) -> void:
		pass


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var hero := args[0] if args.size() > 0 else "goku"
	var n := int(args[1]) if args.size() > 1 else 1
	var proxy := FixtureMain.new()
	if args.size() > 2 and args[2] == "quick":
		proxy.settings["reduced_motion"] = true
	root.add_child(proxy)
	var b := BATTLE.instantiate() as Control
	b.set("main", proxy)
	b.set("party_ids", [hero])
	b.set("encounter_id", "clock_warden")
	b.set("options", {"levels": {hero: 50}, "enemy_level": 30, "story": true, "seed": 3, "specials": ["ultimate"]})
	b.set("story", true)
	proxy.add_child(b)
	await _settle(b, 20000)
	for i in 15:
		await process_frame
	var st: BattleState = b.get("state")
	var ids: Array = proxy.content.specials_of(hero)
	b.call("_do_action", {"kind": "art", "move": ids[clampi(n - 1, 0, ids.size() - 1)], "target": 0})
	await _settle(b, 40000)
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
