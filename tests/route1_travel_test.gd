extends SceneTree
## Integrated edge travel using the overworld's real movement and warp handlers.
const MAIN := preload("res://scenes/boot/main.tscn")
var main: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func ready_map(id: String) -> OverworldScreen:
	await process_frame
	await process_frame
	for i in 260:
		var w := main.get("current") as OverworldScreen
		if w != null and w.map.id == id:
			if not w.busy:
				return w
			if w.dialog.active:
				w.dialog.emit_signal("_next")
		await process_frame
	check(false, "Overworld did not settle at " + id)
	return null

func move_to_warp(w: OverworldScreen, here: Vector2i, dir: String, dest: String) -> OverworldScreen:
	if w == null:
		return null
	w.player.place(here)
	w.call("_try_step", dir)
	if w.player.frame_walk:
		w.call("_advance_player", 24)
	var next := await ready_map(dest)
	if next != null:
		check(next != w, "Swapped overworld to " + dest)
		check(next.map.warp_at(next.player.cell).is_empty(), dest + " arrives off the return trigger")
	return next

func refused(w: OverworldScreen, here: Vector2i, dir: String) -> void:
	w.player.place(here)
	w.call("_try_step", dir)
	check(w.busy and not w.player.frame_walk and w.player.cell == here, w.map.id + " denies gated " + dir + " and explains why")
	await ready_map(w.map.id)

func _run() -> void:
	main = MAIN.instantiate()
	root.add_child(main)
	(main.get("settings") as Dictionary)["music"] = false
	(main.get("settings") as Dictionary)["sound"] = false
	var save := "user://route1_travel_qa_%d.json" % OS.get_process_id()
	main.set("save_path", save)
	var p := Progression.new_progress(main.get("content"))
	var s := Story.new_story("Travel QA")
	Story.set_flag(s, "intro_done")
	Story.set_flag(s, "start_thought")
	p["story"] = s
	main.set("progress", p)
	main.call("show_overworld")
	var w := await ready_map(Story.TOWN)
	if w != null:
		await refused(w, Vector2i(29, 2), "up")
		Story.give_starter(s, "iron_man")
		w = await move_to_warp(w, Vector2i(29, 2), "up", "route1")
	if w != null and w.map.id == "route1":
		var off_grass := 0
		for a: Actor in w.wilds.values():
			if not w.map.is_tall_grass(a.cell):
				off_grass += 1
		check(off_grass == 0 and w.blots.is_empty(), "No random Blots in the lower trail, and wild heroes only in the grass (%d off it)" % off_grass)
		var npc_cells := {}
		for npc: Actor in w.npcs.values():
			npc_cells[npc.cell] = true
		check(not w.map.find_path(w.player.cell, Vector2i(23, 1), npc_cells).is_empty(), "Lower trail can bypass both trainers")
		w = await move_to_warp(w, Vector2i(23, 1), "up", "route1_fork")
	if w != null and w.map.id == "route1_fork":
		check(w.wilds.is_empty() and w.blots.is_empty(), "No random Humanmons or Blots added in the clearing")
		await refused(w, Vector2i(4, 6), "up")
		await refused(w, Vector2i(41, 9), "up")
		await refused(w, Vector2i(23, 1), "up")
		Story.set_flag(s, "route1_spar_complete")
		Story.set_flag(s, RivalScenes.DONE_FLAG)   # travel only: Jun's battle is tested in rival_reveal_test.gd
		# Fork door -> gatehouse room -> through the back curtain -> the Approach -> Kogane, and the same way back
		w = await move_to_warp(w, Vector2i(41, 9), "up", "kogane_gatehouse")
		w = await move_to_warp(w, Vector2i(8, 5), "up", "kogane_approach")
		w = await move_to_warp(w, Vector2i(28, 7), "right", "kogane_crossing")
		w = await move_to_warp(w, Vector2i(1, 34), "left", "kogane_approach")
		w = await move_to_warp(w, Vector2i(4, 14), "down", "kogane_gatehouse")
		w = await move_to_warp(w, Vector2i(8, 10), "down", "route1_fork")
		w = await move_to_warp(w, Vector2i(4, 6), "up", "sable_ink_cave")
		w = await move_to_warp(w, Vector2i(34, 23), "right", "route1_fork")
		w = await move_to_warp(w, Vector2i(23, 1), "up", "windline_ridge")
		w = await move_to_warp(w, Vector2i(16, 22), "down", "route1_fork")
		w = await move_to_warp(w, Vector2i(23, 34), "down", "route1")
		w = await move_to_warp(w, Vector2i(23, 34), "down", Story.TOWN)
	if w != null:
		check(s["map"] == Story.TOWN, "Returns to Hopewell without a dead end")
		check(s["pos"] == [29, 2], "Maintains safe Hopewell return coordinates")
	main.queue_free()
	await process_frame
	await process_frame
	print("ROUTE 1 TRAVEL: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
