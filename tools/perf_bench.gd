extends SceneTree
## Frame-time benchmark for the busiest places in the game (for keeping the browser build at 60 fps).
## Walks the player around several big maps (day, night and rain) and plays a battle on the real
## screens, then prints, per scene: the average and the slowest 1% frame time, the time spent in
## scripts each frame, and the draw calls / canvas items the renderer had to send.
## Run windowed (a real renderer is needed for draw calls), with no frame cap:
##   godot --path . --rendering-driver opengl3 --max-fps 0 --disable-vsync -s res://tools/perf_bench.gd
## Extra user args after "--":  --only=<scene>   --seconds=<n>   --low-effects   --performance
##   --blame    hide each drawing node in turn and list how many draw calls it costs
##   --sblame   pause each kind of script in turn and list how much time per frame it takes
##   --dump     list every visible thing that draws
## "scripts" is the time from the start of a frame to the start of drawing, "render" the drawing itself.
## Under a software renderer (llvmpipe) "render" is mostly filling pixels; a real graphics card is far faster.
## Not part of the test suite: the numbers depend on the machine. Compare runs on the same machine.

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"
const SCENES := [
	# [label, map, clock minute, weather]
	["hopewell_day", "hopewell_town", 720, "clear"],
	["route1_day", "route1", 720, "clear"],
	["kogane_night_rain", "kogane_crossing", 1320, "rain"],
	["kogane_day", "kogane_crossing", 720, "clear"],
	["windline_ridge", "windline_ridge", 960, "clear"],
	["cable_trail_rain", "windline_cable_trail", 720, "rain"],
	["skystep_haven", "skystep_haven", 720, "clear"],
	["clockspire", "clockspire", 1100, "clear"],
	["bamboo_night", "kogane_bamboo_grove", 1320, "clear"],
]

var main: Control
var seconds := 6.0
var only := ""
var low := false
var perf := false   # Options > Graphics > Performance (draws at 640x360)
var dump := false
var blame := false
var sblame := false
var rows: Array[String] = []
var _t0 := 0
var _t1 := 0
var _cpu_script := 0.0   # summed over the frames being measured
var _cpu_draw := 0.0
var _counting := false
var _last_split := Vector2.ZERO


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
		elif a.begins_with("--seconds="):
			seconds = float(a.trim_prefix("--seconds="))
		elif a == "--low-effects":
			low = true
		elif a == "--performance":
			perf = true
		elif a == "--dump":
			dump = true
		elif a == "--blame":
			blame = true
		elif a == "--sblame":
			sblame = true
	process_frame.connect(func(): _t0 = Time.get_ticks_usec())
	RenderingServer.frame_pre_draw.connect(func(): _t1 = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func():
		if _counting and _t0 > 0 and _t1 >= _t0:
			_last_split = Vector2((_t1 - _t0) / 1000.0, (Time.get_ticks_usec() - _t1) / 1000.0)
			_cpu_script += _last_split.x
			_cpu_draw += _last_split.y)
	_run.call_deferred()


func _story(map_id: String, minute: int, weather: String) -> Dictionary:
	var s := Story.new_story("Bench")
	for f in ["intro_done", "start_thought", "route1_spar_complete"]:
		Story.set_flag(s, f)
	Story.give_starter(s, "iron_man")
	var m := TownMap.load_file(PATH % map_id)
	var name := "entrance" if m.spawns.has("entrance") else str(m.spawns.keys()[0])
	var p: Array = m.spawn(name)
	s["map"] = map_id
	s["pos"] = [int(p[0]), int(p[1])]
	s["facing"] = "down"
	s["clock"] = minute
	s["weather_force"] = weather
	return s


func _use(s: Dictionary) -> void:
	var content: ContentDB = main.get("content")
	var progress := Progression.new_progress(content)
	progress["story"] = s
	main.set("progress", progress)
	main.set("wild_spawns", false)


func _release_all() -> void:
	for d in ["up", "down", "left", "right"]:
		Input.action_release("ui_" + d)


## Frames until the map is free (lines said, scenes skipped).
func _settle() -> void:
	for _i in range(600):
		var w := main.get("current") as OverworldScreen
		if w != null and w.dialog != null and w.dialog.active:
			if bool(w.dialog.get("_choosing")):
				w.dialog.emit_signal("_picked", 0)
			else:
				w.dialog.emit_signal("_next")
		elif w != null and not w.busy:
			return
		await process_frame


func _measure(label: String, drive: Callable) -> void:
	var frames: Array[float] = []
	var draws := 0.0
	var items := 0.0
	var prims := 0.0
	var last := Time.get_ticks_usec()
	var start := last
	var n := 0
	_cpu_script = 0.0
	_cpu_draw = 0.0
	_counting = true
	while Time.get_ticks_usec() - start < int(seconds * 1000000.0):
		await drive.call(n)
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		if (now - last) > 40000 and n > 0:
			var pl := ""
			var cw := main.get("current") as OverworldScreen
			if cw != null and cw.player != null:
				pl = "player at %s facing %s moving %s" % [cw.player.cell, cw.player.facing, cw.player.moving]
			print("  slow frame %d: %.1f ms (scripts %.1f, render %.1f) %s" % [n, (now - last) / 1000.0, _last_split.x, _last_split.y, pl])
		last = now
		n += 1
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		items += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	_counting = false
	_release_all()
	frames.remove_at(0)
	var avg := 0.0
	for f in frames:
		avg += f
	avg /= frames.size()
	var sorted := frames.duplicate()
	sorted.sort()
	var p99: float = sorted[int(sorted.size() * 0.99)]
	var worst: float = sorted.back()
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var row := "%-20s avg %6.2f ms (%5.1f fps)  p99 %6.2f  worst %6.2f  scripts %5.2f ms  render %5.2f ms  draws %6.0f  prims %7.0f  nodes %5.0f" % [
		label, avg, 1000.0 / avg, p99, worst, _cpu_script / n, _cpu_draw / n, draws / n, prims / n, nodes]
	print(row)
	rows.append(row)


func _walk(n: int) -> void:
	# a slow loop: right, down, left, up, 45 frames each, so the camera keeps moving
	var dirs := ["right", "down", "left", "up"]
	var d: String = dirs[(n / 45) % 4]
	for o in dirs:
		if o == d:
			Input.action_press("ui_" + o)
		else:
			Input.action_release("ui_" + o)


func _run() -> void:
	main = MAIN.instantiate()
	main.set("save_path", "user://perf_bench_%d.json" % Time.get_ticks_usec())
	root.add_child(main)
	for _i in range(10):
		await process_frame
	var s: Dictionary = main.get("settings")
	for k in ["music_vol", "sfx_vol", "ambience_vol", "master_vol"]:
		if s.has(k):
			s[k] = 0
	s["clock"] = "game"
	s["weather"] = true
	if low:
		s["low_effects"] = true
	if perf:
		s["graphics"] = "performance"
		s["low_effects"] = true
		main.call("apply_settings")
	print("renderer: ", RenderingServer.get_video_adapter_name(), " / ", RenderingServer.get_current_rendering_driver_name(),
		"  window ", DisplayServer.window_get_size(), "  low effects: ", low, "  performance: ", perf)
	for sc in SCENES:
		if only != "" and not str(sc[0]).contains(only):
			continue
		_use(_story(sc[1], sc[2], sc[3]))
		main.call("show_overworld")
		for _i in range(5):
			await process_frame
		await _settle()
		for _i in range(30):
			await process_frame
		if dump:
			_dump(main, 0)
		if blame:
			await _blame(str(sc[0]))
		if sblame:
			await _script_blame(str(sc[0]))
		await _measure(str(sc[0]), _walk)
	if only == "" or "battle".contains(only):
		await _battle()
	print("---- summary ----")
	for r in rows:
		print(r)
	quit(0)


func _battle() -> void:
	_use(_story("route1", 720, "clear"))
	main.call("show_overworld")
	for _i in range(10):
		await process_frame
	main.call("start_wild_battle", "goku", 8, "bench_goku")
	for _i in range(90):
		await process_frame
	var b: Control = main.get("current")
	if b == null or not b.has_method("_do_action"):
		print("battle: could not open")
		return
	if dump:
		_dump(main, 0)
	if blame:
		await _blame("battle")
	if sblame:
		await _script_blame("battle")
	await _measure("battle_menu", func(_n): pass)
	await _measure("battle_fighting", func(_n):
		if not is_instance_valid(b) or main.get("current") != b:
			return
		var st: BattleState = b.get("state")
		var mode := str(b.get("mode"))
		var idle := not bool(b.get("_busy"))
		if mode == "main" and idle and st != null and st.result == "":
			var f := st.fighter(0)
			for mid in f.moves:
				if BattleEngine.check_action(st, {"kind": "move", "move": mid}) == "":
					b.call("_do_action", {"kind": "move", "move": mid})
					return
			b.call("_do_action", {"kind": "guard", "style": "block"})
		elif mode != "main" and mode != "end" and mode != "replace":
			b.call("_do_advance"))


## Lists every visible thing that draws, with its script and size on screen (for finding big layers).
func _dump(n: Node, depth: int) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	var info := ""
	if n is Control:
		info = "rect %s" % (n as Control).get_global_rect().size
	elif n is Sprite2D and (n as Sprite2D).texture != null:
		info = "tex %s" % (n as Sprite2D).texture.get_size()
	elif n is TextureRect and (n as TextureRect).texture != null:
		info = "tex %s" % (n as TextureRect).texture.get_size()
	var scr: Script = n.get_script()
	var sname := scr.resource_path.get_file() if scr != null else ""
	if n is CanvasItem and (n as CanvasItem).material != null:
		info += " material"
	print("  ".repeat(depth), n.get_class(), " ", n.name, " ", sname, " ", info)
	for c in n.get_children():
		_dump(c, depth + 1)


var render_ms := 0.0   # set by _draws(): the drawing time per frame over the same frames


func _draws() -> float:
	var t := 0.0
	for _i in range(3):
		await process_frame
	_cpu_draw = 0.0
	_counting = true
	for _i in range(12):
		await process_frame
		t += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_counting = false
	render_ms = _cpu_draw / 12.0
	return t / 12.0


## Hides each drawing node in turn and prints how many draw calls it was costing (the biggest first).
func _blame(label: String) -> void:
	var base: float = await _draws()
	var base_ms := render_ms
	var found: Array = []
	var nodes: Array[Node] = []
	_collect(main, nodes)
	for n in nodes:
		var ci := n as CanvasItem
		if not ci.visible:
			continue
		ci.visible = false
		var d: float = await _draws()
		ci.visible = true
		if base - d >= 2.0 or base_ms - render_ms >= 1.0:
			var scr: Script = n.get_script()
			found.append([base - d, "%s %s %s  (drawing %.1f ms less)" % [n.get_class(), n.name, scr.resource_path.get_file() if scr != null else "", base_ms - render_ms], n.get_path()])
	found.sort_custom(func(a, b): return a[0] > b[0])
	print("blame %s: %.0f draws, drawing %.1f ms" % [label, base, base_ms])
	for f in found.slice(0, 25):
		print("   -%4.0f  %s  (%s)" % [f[0], f[1], f[2]])


func _collect(n: Node, out: Array[Node]) -> void:
	for c in n.get_children():
		if c is CanvasItem:
			out.append(c)
		_collect(c, out)


func _script_ms(frames := 40) -> float:
	_cpu_script = 0.0
	_counting = true
	for _i in range(frames):
		await process_frame
	_counting = false
	return _cpu_script / frames


## Turns off each kind of script in turn (by file) and prints how much script time per frame it was taking.
func _script_blame(label: String) -> void:
	var nodes: Array[Node] = []
	_collect_all(main, nodes)
	var by_script: Dictionary = {}
	for n in nodes:
		var scr: Script = n.get_script()
		var key := scr.resource_path if scr != null and scr.resource_path != "" else ("inner %s under %s" % [n.get_class(), (n.get_parent().get_script() as Script).resource_path.get_file() if n.get_parent() != null and n.get_parent().get_script() != null else "?"] if scr != null else "")
		if key == "" or not (n.is_processing() or n.is_physics_processing()):
			continue
		if not by_script.has(key):
			by_script[key] = []
		by_script[key].append(n)
	var base: float = await _script_ms()
	var rows2: Array = []
	for key in by_script:
		for n in by_script[key]:
			n.set_process(false)
		var t: float = await _script_ms()
		for n in by_script[key]:
			if is_instance_valid(n):
				n.set_process(true)
		rows2.append([base - t, "%s x%d" % [str(key).get_file() if not str(key).begins_with("inner") else str(key), by_script[key].size()]])
	rows2.sort_custom(func(a, b): return a[0] > b[0])
	print("script blame %s: %.2f ms" % [label, base])
	for r in rows2.slice(0, 12):
		print("   %6.3f ms  %s" % r)


func _collect_all(n: Node, out: Array[Node]) -> void:
	for c in n.get_children():
		out.append(c)
		_collect_all(c, out)
