extends SceneTree
## Plays Valgrim's ropeway lesson (or one of his supers) for recording.
## xvfb-run -a godot --path . --write-movie /tmp/x.avi --fixed-fps 30 -s tools/storm_capture.gd -- MODE [PARTY]
##   MODE: "all" plays the whole lesson to the end; a move id (e.g. valgrim_godfall) plays that one turn.
##   PARTY: comma list of heroes (default goku,kratos,batman).

const BATTLE := preload("res://scenes/battle/battle.tscn")


class FixtureMain extends Node:
	var content := ContentDB.load_default()
	var progress := {"story": {}}
	var settings := {"battle_theme": "classic", "text_speed": "fast", "reduced_motion": false, "battle_speed": "2x"}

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
	var mode := args[0] if args.size() > 0 else "all"
	var party := (args[1] if args.size() > 1 else "goku,kratos,batman").split(",")
	if args.size() > 2 and args[2] == "quick":
		pass
	var proxy := FixtureMain.new()
	if args.size() > 2 and args[2] == "quick":
		proxy.settings["reduced_motion"] = true
	root.add_child(proxy)
	var b := BATTLE.instantiate() as Control
	b.set("main", proxy)
	b.set("party_ids", Array(party))
	b.set("encounter_id", BattleEngine.STORM_LESSON)
	b.set("background", "ropeway_storm")
	var levels := {}
	for p in party:
		levels[p] = 18
	b.set("options", {"levels": levels, "enemy_level": BattleEngine.STORM_LESSON_LEVEL, "story": true, "seed": 5,
		"specials": ["ultimate"]})
	b.set("story", true)
	proxy.add_child(b)
	await _settle(b, 20000)
	for i in 20:
		await process_frame
	var turns := 14 if mode == "all" else 1
	if mode != "all":
		var st: BattleState = b.get("state")
		st.turn = BattleEngine.STORM_LESSON_MOVES.find(mode) + 1
	for k in turns:
		var st: BattleState = b.get("state")
		if st.result != "":
			break
		var me := st.fighter(0)
		b.call("_do_action", {"kind": "move", "move": me.moves[0], "target": 0})
		await _settle(b, 40000)
		if b.get("mode") == "replace":
			# a hero went down: send out the next one
			for i in st.teams[0].size():
				if (st.teams[0][i] as Fighter).alive():
					b.call("_do_replace", i)
					break
			await _settle(b, 20000)
	await _settle(b, 20000)
	for i in 90:
		await process_frame
	quit()


## Clicks through the text until the battle waits for a command (or ends).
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
