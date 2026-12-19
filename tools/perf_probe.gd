extends SceneTree
## Measures how heavy each busy place is, to find hot spots for slow laptops and phones.
## xvfb-run -a godot --path . -s tools/perf_probe.gd -- [low] map:x:y [map:x:y ...]
## Prints, per place: average and worst frame time (ms) of the game's own work (process), draw calls and nodes.
## "low" turns the Low effects setting on first.
const MAIN := preload("res://scenes/boot/main.tscn")
var main: Control


func _initialize() -> void:
	run.call_deferred()


func story_with(party: Array, flags: Array) -> Dictionary:
	var story := Story.new_story("Tester")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete"] + flags:
		Story.set_flag(story, f)
	Story.give_starter(story, str(party[0]))
	for i in range(1, party.size()):
		Story.add_caught(story, str(party[i]), 28, 0)
	return story


func run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", "user://perf_%d.json" % OS.get_process_id())
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["music"] = false
	settings["weather"] = true
	settings["clock"] = "game"
	if args.has("low"):
		settings["low_effects"] = true
		args.erase("low")
	for scene in args:
		var p := str(scene).split(":")
		main.set("wild_spawns", true)
		var story := story_with(["iron_man", "thor"], ["clock_warden_defeated", "rift_warden_defeated", "sable_ink_warden_defeated", "north_rail_arrived", "cs_arrived"])
		story["map"] = p[0]
		story["pos"] = [int(p[1]), int(p[2])]
		story["facing"] = "down"
		(main.get("progress") as Dictionary)["story"] = story
		main.call("show_overworld")
		for _i in 240:
			await process_frame
			var w := main.get("current") as Control
			if w != null and w.get("dialog") != null and bool(w.get("dialog").get("active")):
				w.get("dialog").emit_signal("_next")
		var proc: Array[float] = []
		var draws := 0
		var t0 := Time.get_ticks_usec()
		for _i in 240:
			await process_frame
			proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		var wall := float(Time.get_ticks_usec() - t0) / 1000.0 / 240.0
		proc.sort()
		var avg := 0.0
		for v in proc:
			avg += v
		avg /= proc.size()
		print("PERF %-22s process avg %.2f ms  p95 %.2f ms  frame %.2f ms  draws %d  nodes %d" % [p[0], avg, proc[int(proc.size() * 0.95)], wall, draws, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
		if OS.get_environment("PERF_SPLIT") != "":
			await split()
		if OS.get_environment("PERF_DRAW") != "":
			await draw_split()
	main.queue_free()
	await process_frame
	quit()


func _avg(frames: int) -> float:
	var t := 0.0
	for _i in frames:
		await process_frame
		t += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	return t / frames


## Which scripts cost the most: switch each one's _process off for a moment and see what it saves.
func split() -> void:
	var groups := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n.is_processing() or n.is_physics_processing():
			var sc: Script = n.get_script()
			var key := sc.resource_path if sc != null else n.get_class()
			if not groups.has(key):
				groups[key] = []
			(groups[key] as Array).append(n)
	var base: float = await _avg(90)
	var rows := []
	for key in groups:
		for n: Node in groups[key]:
			n.set_process(false)
		var t: float = await _avg(60)
		for n: Node in groups[key]:
			if is_instance_valid(n):
				n.set_process(true)
		rows.append([base - t, key, (groups[key] as Array).size()])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows.slice(0, 8):
		print("  SPLIT saves %.2f ms  %s x%d" % [r[0], r[1], r[2]])


func _wall(frames: int) -> float:
	await process_frame
	var t0 := Time.get_ticks_usec()
	for _i in frames:
		await process_frame
	return float(Time.get_ticks_usec() - t0) / 1000.0 / frames


## Which visible layers cost the most to draw: hide each child of the screen (and of its world) for a moment.
func draw_split() -> void:
	var w := main.get("current") as Node
	var items: Array = []
	for n in w.get_children():
		items.append(n)
		for c in n.get_children():
			items.append(c)
	var base: float = await _wall(60)
	var rows := []
	for n in items:
		if not (n is CanvasItem) or not (n as CanvasItem).visible:
			if n is CanvasLayer and (n as CanvasLayer).visible:
				(n as CanvasLayer).visible = false
				var t2: float = await _wall(40)
				(n as CanvasLayer).visible = true
				rows.append([base - t2, "%s (%s)" % [n.name, n.get_class()]])
			continue
		(n as CanvasItem).visible = false
		var t: float = await _wall(40)
		(n as CanvasItem).visible = true
		var sc: Script = n.get_script()
		rows.append([base - t, "%s (%s)" % [n.name, sc.resource_path.get_file() if sc != null else n.get_class()]])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("  DRAW base %.2f ms" % base)
	for r in rows.slice(0, 10):
		print("  DRAW saves %.2f ms  %s" % [r[0], r[1]])
