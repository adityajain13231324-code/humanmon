extends SceneTree
## Run from the project: godot --headless --path . -s res://tests/place_ambience_test.gd
## Place sounds (data/audio/place_ambience.json + assets/ambience/places/): every loop loads and loops,
## the table picks the right loop by map, time, weather and story, and the real game plays it.

var failures := 0
var checks := 0

func _init() -> void:
	call_deferred("_run")

func expect(value: bool, what: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + what)

func _run() -> void:
	# 1. every loop in the table is a real, looping-length file
	var loops := PlaceAmbience.all_loops()
	expect(loops.size() >= 10, "the table names the place loops")
	for n in loops:
		var p := "res://assets/ambience/places/%s.ogg" % n
		expect(ResourceLoader.exists(p), "file for " + n)
		if ResourceLoader.exists(p):
			var st: AudioStream = load(p)
			expect(st is AudioStreamOggVorbis, n + " is an ogg loop")
			expect(st.get_length() > 15.0 and st.get_length() < 25.0, n + " is about 20 seconds")
	# every map the table names exists
	for id in (PlaceAmbience.data().get("maps", {}) as Dictionary).keys():
		expect(Story.MAPS.has(id) or id == Story.TOWN or FileAccess.file_exists("res://data/maps/%s.json" % id), "map exists: " + str(id))

	# 2. picking rules
	var story := Story.new_story("Amb")
	var r := PlaceAmbience.pick("hopewell_town", story, 0.0, "clear")
	expect(str(r["track"]) == "places/hopewell_town_day", "Hopewell by day has its town crowd")
	expect(str(PlaceAmbience.pick("hopewell_town", story, 1.0, "clear")["track"]) == "", "the crowd goes home at night")
	var wet := PlaceAmbience.pick("hopewell_town", story, 0.0, "rain")
	expect(float(wet["db"]) < float(r["db"]), "rain covers the crowd a little")
	expect(str(PlaceAmbience.pick("clockspire", story, 0.0, "clear")["track"]) == "places/clockspire_frozen", "frozen Clockspire: one stuck tick")
	expect(str(PlaceAmbience.pick("clockspire_clockshop", story, 0.0, "clear")["track"]) == "places/clockshop_ticks", "the clock shop ticks")
	Story.set_flag(story, "clock_warden_defeated")
	expect(str(PlaceAmbience.pick("clockspire", story, 0.0, "clear")["track"]) == "places/clockspire_awake", "after the Clock Warden every clock ticks again")
	expect(str(PlaceAmbience.pick("clockspire", story, 1.0, "clear")["track"]) == "places/clockspire_awake", "the clocks keep ticking at night")
	expect(str(PlaceAmbience.pick("windline_cable_trail", story, 0.0, "clear")["track"]) == "places/ropeway_wind", "the cable trail has its wind")
	expect(str(PlaceAmbience.pick("bedroom", story, 0.0, "clear")["track"]) == "", "places without a place sound stay as they were")
	expect(str(PlaceAmbience.ride()["track"]) == "places/ropeway_wind", "the ropeway ride has its wind")

	# 3. the real game: Hopewell plays its place sound, the ride adds wind and takes it away
	var scene: PackedScene = load("res://scenes/boot/main.tscn")
	var main: Control = scene.instantiate()
	main.set("save_path", "user://place_amb_%s.json" % Crypto.new().generate_random_bytes(8).hex_encode())
	main.set("wild_spawns", false)
	var settings: Dictionary = main.get("settings")
	settings["music"] = false
	root.add_child(main)
	await process_frame
	expect(str(main.call("ambience_path", "places/library_hush")) == "res://assets/ambience/places/library_hush.ogg", "place loops are found")
	expect(str(main.call("ambience_path", "wind")).begins_with("res://assets/ambience/"), "old loops still resolve")
	var progress: Dictionary = main.get("progress")
	var s2 = Story.new_story("Amb")
	Story.set_flag(s2, "start_thought")
	progress["story"] = s2
	main.call("show_overworld")
	await create_timer(.6).timeout
	var world = main.get("current")
	expect(world != null and world.get("atmo") != null, "the overworld opened")
	if world != null and world.get("atmo") != null:
		var atmo: Atmosphere = world.get("atmo")
		var want := PlaceAmbience.pick(atmo.map.id, s2, atmo.night, atmo.weather)
		var now: Dictionary = main.get("_amb_now")
		expect(str(now.get("place", "")) == str(want["track"]), "the game plays the place sound the table picks (%s on %s)" % [str(want["track"]), atmo.map.id])
		if str(want["track"]) != "":
			var p: AudioStreamPlayer = (main.get("_amb") as Dictionary).get("place")
			expect(p != null and p.playing, "the place loop is playing")
			expect(p != null and p.stream is AudioStreamOggVorbis and (p.stream as AudioStreamOggVorbis).loop, "the place loop is set to loop")
	var ride := RopewayRide.new()
	ride.main = main
	main.add_child(ride)
	await process_frame
	expect(str((main.get("_amb_now") as Dictionary).get("ride", "")) == "places/ropeway_wind", "the ropeway ride plays wind")
	ride.call("_finish")
	await process_frame
	expect(str((main.get("_amb_now") as Dictionary).get("ride", "x")) == "", "docking takes the ride wind away")
	ride.queue_free()
	print("PLACE_AMBIENCE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
