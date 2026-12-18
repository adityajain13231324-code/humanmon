extends SceneTree
## Saves frames of one battle turn so staged attacks can be looked at.
## xvfb-run -a godot --path . -s tools/attack_capture.gd -- OUT PARTY ENCOUNTER MOVES [FRAMES] [STEP]
##   PARTY and MOVES are comma lists (MOVES: one per hero that acts; doubles take two)
## Example: ... -- /tmp/cap luffy first_fight gum_gum_whip 80 2

const BATTLE := preload("res://scenes/battle/battle.tscn")


class FixtureMain extends Node:
	var content := ContentDB.load_default()
	var progress := {"story": {}}
	var settings := {"battle_theme": "classic", "text_speed": "instant", "reduced_motion": false}

	func sfx(_n: String) -> void:
		pass

	func sfx_pitched(_n: String, _p: float) -> void:
		pass


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var party := args[1].split(",")
	var enc := args[2]
	var moves := args[3].split(",")
	var frames := int(args[4]) if args.size() > 4 else 80
	var step := int(args[5]) if args.size() > 5 else 2
	DirAccess.make_dir_recursive_absolute(out)
	var proxy := FixtureMain.new()
	root.add_child(proxy)
	var b := BATTLE.instantiate() as Control
	b.set("main", proxy)
	b.set("party_ids", Array(party))
	b.set("encounter_id", enc)
	var levels := {}
	for p in party:
		levels[p] = 30
	b.set("options", {"levels": levels, "enemy_level": 22, "story": true, "seed": 5})
	b.set("story", true)
	proxy.add_child(b)
	await _commands(b)
	for i in 60:
		await process_frame
	for m in moves:
		var kind := "ultimate" if m.begins_with("!") else "move"
		var action := {"kind": kind, "move": m.trim_prefix("!"), "target": 0}
		b.call("_do_action", action)
		await process_frame
	var n := 0
	for i in frames:
		await process_frame
		if b.get("mode") == "main" and not b.get("_busy"):
			break
		if not b.get("_typing") and int(b.get("_attack_side")) < 0:
			b.call("_do_advance")
		if i % step == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("f%03d.png" % n))
			n += 1
	print("saved %d frames" % n)
	quit()


func _commands(b: Control) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while (b.get("_busy") or b.get("mode") != "main") and Time.get_ticks_msec() < deadline:
		b.call("_do_advance")
		await process_frame
