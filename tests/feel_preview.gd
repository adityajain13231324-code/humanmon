extends SceneTree
## Pictures of the Chapter 5 and 6 cutscene pieces, for a person to look at (not part of check_everything):
## a chapter card, a Warden's name splash, the six Stones ring, Ms. Reed's storybook and an ECHO memory.
## xvfb-run -a godot --path . --rendering-driver opengl3 -s tests/feel_preview.gd   (pictures go to user://feel/)

const MAIN := preload("res://scenes/boot/main.tscn")
const PATH := "res://data/maps/%s.json"

var main: Control
var story: Dictionary
var out := "user://feel"


func _initialize() -> void:
	run.call_deferred()


func shot(name: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("saved ", name)


func wait(s: float) -> void:
	await create_timer(s).timeout


func setup(id: String, spawn := "entrance") -> OverworldScreen:
	var m := TownMap.load_file(PATH % id)
	var p := m.spawn(spawn)
	story["map"] = id
	story["pos"] = [int(p[0]), int(p[1])]
	story["facing"] = str(p[2])
	main.call("show_overworld")
	for _i in range(600):
		await process_frame
		var w := main.get("current") as OverworldScreen
		if w != null and w.map != null and w.map.id == id:
			if w.dialog.active and not bool(w.dialog.get("_choosing")):
				w.dialog.emit_signal("_next")
			if not w.busy:
				return w
	return main.get("current") as OverworldScreen


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", "user://feel_preview.json")
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["reduced_motion"] = false
	story = Story.new_story("Feel")
	for f in ["intro_done", "start_thought", "mom_welcomed_starter", "got_gift", "route1_spar_complete", "sable_ink_warden_defeated",
			"pagoda_cleared", "kratos_joined", "ropeway_fixed", "skystep_haven_open", "skysteps_open", "rift_warden_defeated",
			"north_rail_open", "clock_warden_defeated", "lantern_warden_defeated", "lw_arrival_seen", "lw_relit", "iron_warden_defeated",
			"im_arrival_seen", "foundry_cooled", "reed_book_found", "reed_book_returned", "echo_warden_defeated", "chapter_card_6",
			"ea_arrival_seen", "sc_arrival_seen"]:
		Story.set_flag(story, f)
	for st in ["reality", "space", "time", "soul", "power"]:
		Story.awaken_stone(story, st)
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)
	# 1. a chapter card
	var w := await setup("ironmouth")
	var card := ChapterCard.new()
	card.number = 5
	card.title = "Iron and Sparks"
	card.awake = ["reality", "space", "time", "soul"]
	w.add_child(card)
	card.play(false)
	await wait(2.4)
	await shot("1_chapter_card")
	await wait(4.0)
	card.queue_free()
	# 2. the Warden name splash (the same one the other Wardens have)
	var c := await setup("foundry_crucible")
	c.boss_splash("iron_warden", "Iron Warden", "Lv 44  ·  Keeper of the Power Stone", Color("8e4fc9"))
	await wait(1.1)
	await shot("2_boss_splash")
	await wait(2.0)
	# 3. the six Stones ring
	var s := await setup("echo_stacks")
	Story.awaken_stone(story, "mind")
	var ring := SixStonesScene.new()
	ring.position = s.player.position + Vector2(0, -18)
	ring.z_index = 50
	(s.get("_world") as Node).add_child(ring)
	ring._run(main, s)
	await wait(4.6)
	await shot("3_six_stones")
	await wait(3.0)
	# 4. the storybook
	var lib := await setup("library")
	var book := Storybook.new()
	var text: StoryText = lib.get("text")
	var entry: Dictionary = (text.section("npcs").get("librarian", {}) as Dictionary).get("talk", [])[0]
	book.pages = entry.get("pages", [])
	lib.add_child(book)
	book._a = 1.0
	for i in book.pages.size():
		book.page = i
		book._turn = 1.0
		await wait(0.4)
		await shot("4_book_%d" % (i + 1))
	book.queue_free()
	# 5. an ECHO memory at the Route 1 pedestals
	var r := await setup("route1")
	r.player.place(Vector2i(8, 5))
	r.player.face("up")
	var ghost: Actor = await r.call("_echo_ghost", Vector2i(8, 4))
	await wait(0.2)
	await shot("5_echo_ghost")
	if ghost != null:
		ghost.queue_free()
	quit(0)
