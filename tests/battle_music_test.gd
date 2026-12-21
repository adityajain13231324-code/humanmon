extends SceneTree
## Battle music: every normal battle (wild heroes in every grass area, every route trainer on every map) starts a song,
## the Rift Warden and Valgrim each have their own, and the browser build's stand-ins swap for the real songs when the
## music file arrives (Main.battle_music(), Main.music(), Main.music_pack_arrived()). Every battle (wild, trainers,
## Wardens, Pagoda guardians, the Creator, Valgrim, Goku) also asks for a song the browser has before the music file
## is in, and songs play as streams (not web samples) so the long .ogg songs are heard in the browser too.
## godot --headless --path . -s tests/battle_music_test.gd

const MAIN := preload("res://scenes/boot/main.tscn")
const MAPS := "res://data/maps/"

var main: Control
var story: Dictionary
var checks := 0
var failures := 0
var file := "user://battle_music_test_%d.json" % Time.get_ticks_usec()


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func player() -> AudioStreamPlayer:
	return main.get("_music") as AudioStreamPlayer


func song_is_on(where: String) -> void:
	var now := str(main.get("music_now"))
	check(now != "" and main.call("music_stream", now, true) != null, "%s: a battle song plays (heard '%s')" % [where, now])
	check(player().stream != null and player().playing, "%s: the music player is playing" % where)
	browser_has_one(where)


## The songs the browser has before index.music.pck arrives, by web/split_presets.py's own rules: the title songs,
## the chiptune stand-ins it keeps, and any song that is only a .wav (it stays in the main file).
var _web_main: Array = []
func web_main_songs() -> Array:
	if not _web_main.is_empty():
		return _web_main
	var py := FileAccess.get_file_as_string("res://web/split_presets.py")
	for key in ["KEEP_IN_MAIN", "KEEP_STAND_IN"]:
		var at := py.find(key + " = {")
		check(at >= 0, "split_presets.py still has %s" % key)
		var body := py.substr(at, py.find("}", at) - at)
		var re := RegEx.create_from_string("\"([a-z0-9_]+)\"")
		for m in re.search_all(body):
			_web_main.append(m.get_string(1))
	for f in DirAccess.get_files_at("res://assets/music/"):
		if f.ends_with(".wav"):
			var stem := f.get_basename()
			if not ResourceLoader.exists("res://assets/music/%s.ogg" % stem) and not ResourceLoader.exists("res://assets/music/%s.mp3" % stem):
				_web_main.append(stem)
	return _web_main


## The fight asks for at least one song the browser has from the start, so it is never silent while the songs load.
func browser_has_one(where: String) -> void:
	var wants: Array = main.get("_battle_music_wants")
	var web := web_main_songs()
	check(wants.any(func(t): return web.has(str(t)) and ResourceLoader.exists("res://assets/music/%s.wav" % t)),
			"%s: the browser has a stand-in before the songs arrive (asks %s)" % [where, wants])


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	main = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await process_frame
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["music"] = true   # muted on the bus above, but the songs really start
	settings["sound"] = false
	settings["reduced_motion"] = true
	story = Story.new_story("Music QA")
	Story.give_starter(story, "iron_man")
	(main.get("progress") as Dictionary)["story"] = story
	main.set("wild_spawns", false)

	# 1. Wild heroes in every grass area.
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	for area: String in wild["areas"]:
		var a: Dictionary = wild["areas"][area]
		story["map"] = str(a["map"])
		main.call("music", "", 0.0)
		main.call("start_wild_battle", str(a["pool"][0]["id"]), 5, "qa_" + area)
		await process_frame
		song_is_on("wild battle in " + area)
		var expected := "clockspire_wild_battle" if str(a["map"]) in ["north_rail", "clockspire"] else "battle"
		check(str(main.get("music_now")) == expected, "wild battle in %s plays %s (heard %s)" % [area, expected, main.get("music_now")])

	# 2. Every route trainer and Warden on every map.
	var trainers := 0
	var guardians := 0
	for name in DirAccess.get_files_at(MAPS):
		if not name.ends_with(".json"):
			continue
		var m := TownMap.load_file(MAPS + name)
		for n: Dictionary in m.npcs:
			if str(n.get("event", "")) not in ["route_battle", "trust_battle", "pagoda_battle"] or str(n.get("encounter", "")) == "":
				continue
			trainers += 1
			story["map"] = m.id
			var trial := {"flag": "qa_never", "prize": 0}
			if n.has("music"):
				trial["music"] = str(n["music"])
				trial["music_fallback"] = str(n.get("music_fallback", ""))
			if str(n["event"]) == "pagoda_battle":   # as OverworldScreen.begin_route_trial sets it
				guardians += 1
				trial["guardian"] = true
				trial["music"] = "pagoda_final_battle" if Pagoda.is_roof(m.id) else "pagoda_guardian_battle"
			main.call("music", "", 0.0)
			main.call("start_story_battle", str(n["encounter"]), 5, str(n.get("id", "")), trial)
			await process_frame
			song_is_on("%s on %s" % [n.get("id", "?"), m.id])
			if n.has("music") and bool(main.call("has_music", str(n["music"]))):
				check(str(main.get("music_now")) == str(n["music"]), "%s fights to its own song %s" % [n.get("id", "?"), n["music"]])
	check(trainers > 30 and guardians == 6, "found the route trainers, Wardens, the Creator and the 6 guardians (%d)" % trainers)

	# 2b. The music and jingle players stream their songs in the browser too (web "sample" playback left the long
	# .ogg songs silent there). Desktop only streams, so this is about the setting itself.
	check(player().playback_type == AudioServer.PLAYBACK_TYPE_STREAM, "the music player plays songs as streams")
	settings["music"] = true
	main.call("jingle", "item_jingle")
	var jingles := main.get_children().filter(func(c): return c is AudioStreamPlayer and c.is_in_group("music_jingle"))
	check(not jingles.is_empty() and jingles.all(func(j): return (j as AudioStreamPlayer).playback_type == AudioServer.PLAYBACK_TYPE_STREAM), "jingles stream too")
	check(int(ProjectSettings.get_setting("audio/driver/output_latency.web", 50)) >= 100, "the browser keeps a bigger audio buffer for streamed songs")

	# 2c. Goku's spar.
	main.call("music", "", 0.0)
	main.call("battle_music", ["spar_goku_battle", "battle"], 0.0)
	await process_frame
	song_is_on("Goku's spar")

	# 3. The Rift Warden and Valgrim each have their own song.
	check(bool(main.call("has_music", "rift_warden_battle")) and bool(main.call("has_music", "valgrim_battle")), "both boss songs are in")
	var rw := main.call("music_stream", "rift_warden_battle", true) as AudioStreamOggVorbis
	var vg := main.call("music_stream", "valgrim_battle", true) as AudioStreamOggVorbis
	check(rw != null and vg != null and rw.resource_path != vg.resource_path, "the Rift Warden and Valgrim play different songs")
	check(rw != null and is_equal_approx(rw.loop_offset, 5.53), "the Rift Warden's theme loops after its opening hit")
	check(vg != null and is_equal_approx(vg.loop_offset, 4.51), "Valgrim's song keeps its loop point")
	main.call("music", "", 0.0)
	main.call("start_storm_lesson")
	await process_frame
	check(str(main.get("music_now")) == "valgrim_battle", "Valgrim's lesson plays his song (heard %s)" % main.get("music_now"))
	browser_has_one("Valgrim's lesson")

	# 4. Browser build: a stand-in .wav swaps for the real song once the music file is in.
	main.call("music", "", 0.0)
	main.set("music_now", "battle")
	player().stream = load("res://assets/music/battle.wav")
	player().play()
	main.call("music", "battle", 0.0)
	check(player().stream is AudioStreamWAV, "the stand-in fades out first instead of cutting")
	await create_timer(1.3).timeout
	check(player().stream is AudioStreamMP3, "music() swaps the chiptune stand-in for the owner's battle song")
	check(player().volume_db < float(main.call("_music_db")) - 1.0, "the real song fades in after the stand-in")
	await create_timer(1.7).timeout
	check(is_equal_approx(player().volume_db, float(main.call("_music_db"))), "the fade-in ends at the song's own level")
	# every song's level comes from data/audio/music_levels.json; songs with a silent tail loop before it
	var lv: Dictionary = main.call("music_level", player().stream)
	check(lv.has("gain_db") and float(lv.get("loop_end", 0.0)) > 170.0, "battle.mp3 has a level and a loop end before its silent tail (%s)" % str(lv))
	check(is_equal_approx(float(main.call("_music_db")), float(main.call("music_vol_db", int(main.get("settings").get("music_vol", 80)))) + float(lv["gain_db"])), "the song's gain is added to the slider's level")
	player().seek(float(lv["loop_end"]) + 0.05)
	await process_frame
	await process_frame
	check(player().get_playback_position() < 5.0, "past the loop end the song jumps back to its start, skipping the silent tail")
	main.call("music", "", 0.0)
	main.set("battle_context", "story")
	main.set("_battle_music_wants", ["clockspire_wild_battle", "battle"])
	main.set("music_now", "battle")
	player().stream = load("res://assets/music/battle.wav")
	player().play()
	main.call("music_pack_arrived")
	check(str(main.get("music_now")) == "clockspire_wild_battle", "a battle started before the songs arrived switches to its own song")
	# the old title song left in the player (not playing) no longer hides the swap
	main.set("music_now", "battle")
	player().stop()
	player().stream = load("res://assets/music/title.mp3")
	main.set("_battle_music_wants", ["battle"])
	main.call("music_pack_arrived")
	await process_frame
	check(player().playing and str(main.get("music_now")) == "battle", "a silent battle starts its song when the music file arrives")

	# 5. The music slider is even in decibels: low settings are really quiet (owner: "too loud even at 10").
	var db100 := float(main.call("music_vol_db", 100))
	var db80 := float(main.call("music_vol_db", 80))
	var db50 := float(main.call("music_vol_db", 50))
	var db10 := float(main.call("music_vol_db", 10))
	check(db100 <= -8.0 and db10 <= db100 - 35.0, "music at 10 is at least 35 dB under full (%.1f vs %.1f dB)" % [db10, db100])
	check(is_equal_approx(db100 - db80, db80 - float(main.call("music_vol_db", 60))), "every step on the music slider is the same change in dB")
	check(db50 < db80 and db10 < db50 and float(main.call("music_vol_db", 0)) <= -80.0, "lower is always quieter, and 0 is silent")
	for key in ["sfx_vol", "ambience_vol"]:
		check(is_equal_approx(float(main.call("vol_slider_db", 100)) - float(main.call("vol_slider_db", 80)),
				float(main.call("vol_slider_db", 80)) - float(main.call("vol_slider_db", 60))), "%s uses the same even steps" % key)
		settings[key] = 10
		check(float(main.call("_vol_db", key)) <= -35.0, "%s at 10 is really quiet (%.1f dB)" % [key, float(main.call("_vol_db", key))])
		settings[key] = 0
		check(float(main.call("_vol_db", key)) <= -80.0, "%s at 0 is silent" % key)
		settings[key] = 80
	for key in ["music_vol", "sfx_vol", "ambience_vol"]:
		check(SettingsScreen.vol_steps(key) == 30 and SettingsScreen.step_volume(key, 80, -1) == 77, "%s moves in the same 30 steps" % key)
	settings["music_vol"] = 10
	main.call("apply_settings")
	var gain := float((main.call("music_level", player().stream) as Dictionary).get("gain_db", 0.0))
	check(is_equal_approx(player().volume_db, db10 + gain), "the music player follows the slider (%.1f dB at 10)" % player().volume_db)

	main.queue_free()
	await process_frame
	for p in [file, file + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("battle music: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
