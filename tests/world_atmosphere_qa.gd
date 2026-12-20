extends SceneTree
## godot --headless --path . -s res://tests/world_atmosphere_qa.gd

class MixSpy extends Node:
	var settings := {"clock": "game", "weather": true, "reduced_motion": false}
	var loops: Dictionary = {}
	var track := ""
	var fade := -1.0
	var cues: Array[String] = []

	func ambience(slot: String, name: String, db: float, instant: bool) -> void:
		loops[slot] = {"track": name, "db": db, "instant": instant}

	func music(name: String, crossfade: float) -> void:
		track = name
		fade = crossfade

	func has_music(name: String) -> bool:
		return ResourceLoader.exists("res://assets/music/%s.ogg" % name) or ResourceLoader.exists("res://assets/music/%s.wav" % name)

	func sfx(name: String) -> void:
		cues.append(name)

	func ambience_once(name: String) -> void:
		cues.append(name)

var _checks := 0
var _failures := 0
var _host: Control
var _mix: MixSpy
var _atmo: Atmosphere
var _story: Dictionary
var _world: Node2D


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: ", note)


func _map(id: String, stamp: int = 12 * 60, weather: String = "clear", cell := Vector2i(-1, -1)) -> void:
	if _host != null:
		_host.free()
	_host = Control.new()
	root.add_child(_host)
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world = Node2D.new()
	_host.add_child(_world)
	var banner := PanelContainer.new()
	_host.add_child(banner)
	_atmo = Atmosphere.new()
	_host.add_child(_atmo)
	var m := TownMap.load_file("res://data/maps/%s.json" % id)
	_check(m.errors.is_empty(), id + " assembles")
	_story = {"clock": stamp, "day": 1, "weather_force": weather}
	if cell.x >= 0:
		_story["pos"] = [cell.x, cell.y]
	_mix.cues.clear()
	_atmo.setup(_mix, m, _story, _world, _host, banner)


func _run() -> void:
	_mix = MixSpy.new()
	root.add_child(_mix)
	_map("route1", 18 * 60 - 1)
	_check(_mix.track == "route1_windbreak_trail" and _mix.fade > 0.0, "Route entry requests the correct music with a fade")
	_check(_mix.loops["bed"]["track"] == "route1_stream_wind" and not _mix.loops["bed"]["instant"], "Route entry fades its matching ambience")
	_atmo.tick(2.0, Vector2i(23, 34))
	_check(not _mix.cues.has("clock_chime") and not _mix.cues.has("lights_on"), "A remote trail has no town clock/lamps")

	_map("sable_ink_cave", 12 * 60, "storm")
	_check(_mix.track == "sable_ink_cave" and _mix.loops["bed"]["track"] == "cave_drips", "Sable Cave has its own theme and dripping water, no rooftop rain underground")
	_check(float(_mix.loops["bed"]["db"]) > -6.0, "The cave drips are not turned down like rain heard through a roof")
	_check(not _atmo.outdoors and _atmo.rain == 0.0, "No weather streaks underground")

	_map("kogane_clinic", 12 * 60, "storm")
	_check(_mix.track == "kogane_crossing" and _mix.loops["bed"]["track"] == "rain_heavy" and _mix.loops["bed"]["db"] == -14.0, "Clinic still hears softer rain on its roof")

	_map("windline_ridge")
	_check(_mix.track == "windline_ridge" and _mix.loops["bed"]["track"] == "wind", "The open ridge has a quiet wind bed")
	_atmo.update_sound(Vector2i(12, 8))
	_check(float(_mix.loops["bed"]["db"]) < 0.0, "Ridge wind does not dominate the music")

	_map(Story.TOWN, 12 * 60, "clear", Vector2i(1, 17))
	var nearby := Vector2i(-1, -1)
	for c in _atmo._water:
		for name: String in TownMap.DIRS:
			var p: Vector2i = c + TownMap.DIRS[name]
			if not _atmo.map.is_blocked(p) and _atmo.map.warp_at(p).is_empty():
				nearby = p
				break
		if nearby.x >= 0:
			break
	_check(nearby.x >= 0, "Hopewell has an accessible shoreline")
	_map(Story.TOWN, 12 * 60, "clear", nearby)
	_check(_mix.loops["sea"]["track"] == "sea_waves", "Entering by the ocean picks waves before the first process tick")

	_map(Story.TOWN, 22 * 60, "storm")
	var rain_layer: Control = _atmo._screen
	var smoke: Node2D = _atmo._smoke
	var flashes: ColorRect = _atmo._bolt
	_atmo._lightning()
	_atmo._bolt_tween.pause()
	_atmo._bolt_tween.custom_step(0.04)
	_check(flashes.color.a > 0.0, "Normal storms can show a flash")
	_mix.settings["reduced_motion"] = true
	_atmo.tick(0.01, Vector2i(10, 10))
	var rain_before: Vector2 = rain_layer._pos[0]
	rain_layer._process(0.2)
	_check(rain_layer._pos[0] == rain_before, "Reduced Motion removes moving rain streaks")
	smoke._process(1.0)
	_check(smoke._puffs.is_empty(), "Reduced Motion removes chimney particles")
	_check(flashes.color.a == 0.0, "Reduced Motion cancels an in-flight flash")
	await create_timer(0.2).timeout
	_check(flashes.color.a == 0.0, "Cancelled lightning cannot flash later")

	_mix.settings["reduced_motion"] = false
	_story["weather_force"] = "clear"
	_atmo.tick(9.0, Vector2i(10, 10))
	_check(_atmo.rain == 0.0 and rain_layer.amount == 0.0, "Rain simulation reaches zero")
	# Even when no splash is active, the canvas must redraw once to clear the last rendered streaks.
	rain_layer.amount = 0.55
	rain_layer.set_process(false)
	rain_layer._process(0.0)
	rain_layer._splash_pos.clear()
	rain_layer._splash_age.clear()
	await process_frame
	await process_frame
	var draws := [0]
	rain_layer.draw.connect(func(): draws[0] += 1)
	rain_layer.amount = 0.0
	rain_layer._process(0.0)
	await process_frame
	await process_frame
	_check(draws[0] > 0, "Drying weather redraws and clears the last rain streak without a splash")

	_map(Story.TOWN, 12 * 60, "cloudy")
	var shade: Node2D = _atmo._shade
	var cloud_before: Vector2 = shade._clouds[0]["pos"]
	shade._process(0.2)
	_check(shade._clouds[0]["pos"] != cloud_before, "Normal cloud shadows drift")
	cloud_before = shade._clouds[0]["pos"]
	_mix.settings["reduced_motion"] = true
	_atmo.tick(0.01, Vector2i(10, 10))
	shade._process(0.2)
	_check(shade._clouds[0]["pos"] == cloud_before, "Reduced Motion freezes cloud drift")

	_host.queue_free()
	_mix.queue_free()
	await process_frame
	print("WORLD ATMOSPHERE: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))
