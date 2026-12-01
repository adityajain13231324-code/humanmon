extends Node
## Screenshots of Hopewell Town at different times and weather -> tools/preview/atmo_*.png.
## Run windowed:  Godot.exe --path <project> res://tests/atmosphere_preview.tscn
## Uses its own save file, so the owner's save is never touched.

const SAVE := "user://atmosphere_preview_save.json"
const SHOTS := [
	# name, minute of the day, weather, cell
	["atmo_1_morning", 8 * 60, "clear", [8, 19]],
	["atmo_2_noon_cloudy", 13 * 60, "cloudy", [33, 29]],
	["atmo_3_dusk", 18 * 60 + 40, "clear", [30, 30]],
	["atmo_4_night", 22 * 60, "clear", [30, 30]],
	["atmo_5_night_meadow", 23 * 60, "clear", [10, 11]],
	["atmo_6_rain", 15 * 60, "rain", [30, 33]],
	["atmo_7_storm_night", 21 * 60, "storm", [12, 20]],
	["atmo_8_night_beach", 22 * 60, "clear", [30, 39]],
]

var main: Control


func _ready() -> void:
	AudioServer.set_bus_mute(0, true)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", SAVE)
	add_child(main)
	await frames(5)
	var out := ProjectSettings.globalize_path("res://tools/preview")
	DirAccess.make_dir_recursive_absolute(out)
	for s in SHOTS:
		var story := Story.new_story("Ava")
		Story.set_flag(story, "intro_done")
		Story.set_flag(story, "start_thought")
		story["clock"] = float(s[1])
		story["day"] = 3
		story["weather_force"] = s[2]
		story["pos"] = s[3]
		(main.get("progress") as Dictionary)["story"] = story
		main.call("show_overworld")
		await frames(150)
		var img := get_viewport().get_texture().get_image()
		img.save_png(out.path_join("%s.png" % s[0]))
		print("saved ", s[0])
	main.queue_free()
	await frames(3)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	get_tree().quit()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
