extends SceneTree
## godot --headless --script res://tests/route_life_regressions.gd

const Life := preload("res://scripts/overworld/route_life.gd")

class Host extends Control:
	var settings := {"clock": "game", "weather": false, "reduced_motion": false}

var _checks := 0
var _fails := 0
var _host: Host
var _world: Node2D
var _actors: Node2D


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		push_error(note)


func _map(id: String, terrain_fill: String = ".", reserved: String = "") -> TownMap:
	var m := TownMap.new()
	var terrain: Array = []
	var walk: Array = []
	# Kogane is the big town (72x56); the other test maps stay 48x36.
	var big := id == "kogane_crossing"
	var w := 72 if big else 48
	var h := 56 if big else 36
	for y in range(h):
		var row := terrain_fill.repeat(w)
		if big and y == 42:
			row = ".".repeat(58) + "~" + ".".repeat(13)
		terrain.append(row)
		walk.append(".".repeat(w) if reserved != "campfire" or y != 8 else ".".repeat(12) + "#" + ".".repeat(w - 13))
	m._from({
		"id": id, "width": w, "height": h, "tile": 32,
		"terrain": terrain, "blocked": walk,
		"warps": [{"x": 28, "y": 12, "kind": "door", "to": "elsewhere"}] if reserved == "robin" else [],
	})
	return m


func _make_world() -> void:
	if _world != null:
		_world.free()
	_world = Node2D.new()
	_host.add_child(_world)
	_world.add_child(Node2D.new())
	_actors = Node2D.new()
	_actors.name = "Actors"
	_actors.y_sort_enabled = true
	_world.add_child(_actors)
	_world.add_child(Node2D.new())


func _run() -> void:
	_host = Host.new()
	root.add_child(_host)
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var story := {"clock": 12 * 60, "flags": {}}
	for k: String in Life.SHEETS:
		var s: Dictionary = Life.SHEETS[k]
		var tex := load(Life.ART + str(s["file"])) as Texture2D
		_check(tex != null and tex.get_width() % int(s["frames"]) == 0, "%s imports and frames divide its width" % k)

	_make_world()
	Life.mount(_world, _actors, _map("hopewell_town"), _host, story)
	_check(_world.get_child_count() == 3 and _actors.get_child_count() == 0, "Hopewell receives no decorations")

	_make_world()
	var route := _map("route1", ".", "robin")
	var original := story.duplicate(true)
	Life.mount(_world, _actors, route, _host, story)
	var layer: Node2D = _world.get_node("RouteLife")
	_check(layer.get_index() == 1, "Floating scenery draws below sorted actors")
	_check(_actors.get_node_or_null("robin_28_12") == null, "Never decorate a warp")
	var butterfly: Sprite2D = layer.get_node("monarch_8_24")
	var fireflies: Sprite2D = layer.get_node("fireflies_20_20")
	_check(butterfly.visible and not fireflies.visible, "Only butterfly shows during daylight")
	var first := butterfly.frame
	layer._process(1.0 / 6.0)
	_check(first != butterfly.frame, "Butterfly advances with elapsed time")
	story["clock"] = 22 * 60
	layer._process(0.0)
	_check(not butterfly.visible and fireflies.visible, "Only fireflies show at night")
	_host.settings["weather"] = true
	story["weather_force"] = "storm"
	layer._process(0.0)
	_check(not fireflies.visible, "Storm hides exposed wildlife")
	_host.settings["weather"] = false
	story.erase("weather_force")
	_host.settings["reduced_motion"] = true
	layer._process(0.0)
	_check(not fireflies.visible, "Reduced Motion hides transient drift")
	story["clock"] = original["clock"]
	_check(story == original, "Decoration updates leave the story save untouched")

	_make_world()
	var town := _map("kogane_crossing")
	Life.mount(_world, _actors, town, _host, story)
	layer = _world.get_node("RouteLife")
	_check(layer.get_node_or_null("koi_58_42") != null and layer.get_node_or_null("koi_61_44") == null, "Fish stay on water only")
	var wheel: Sprite2D = layer.get_node("wheel_46_8")
	_check(wheel.frame == 0 and wheel.position == Vector2(1496, 263), "Reduced Motion keeps the baked wheel still and the overlay aligned")
	var banner: Sprite2D = _actors.get_node("banner_12_40")
	_check(banner.visible and banner.frame == 0, "Reduced Motion keeps static world details readable")
	_host.settings["reduced_motion"] = false
	layer._process(0.5)
	_check(wheel.frame != 0, "Waterwheel moves when decoration animation is enabled")

	_make_world()
	Life.mount(_world, _actors, _map("windline_ridge", ".", "campfire"), _host, story)
	_check(_actors.get_node_or_null("campfire_12_8") != null, "Campfire appears only on its reserved nonwalkable tile")
	_make_world()
	Life.mount(_world, _actors, _map("windline_ridge"), _host, story)
	_check(_actors.get_node_or_null("campfire_12_8") == null, "Campfire never sits on a walkable tile")

	var vista := Life.show_vista(_host)
	var dismissed := [false]
	vista.dismissed.connect(func(): dismissed[0] = true)
	await process_frame
	_check(vista.size == _host.size, "Vista covers the full viewport")
	var focus := root.gui_get_focus_owner() as Button
	_check(focus != null and focus.text == "Back to the trail" and focus.size.x >= 120, "Vista has a clear, focused close button")
	var press := InputEventKey.new()
	press.physical_keycode = KEY_ESCAPE
	press.keycode = KEY_ESCAPE
	press.pressed = true
	Input.parse_input_event(press)
	await process_frame
	_check(dismissed[0], "Escape dismisses the lookout")
	await process_frame
	_check(_host.get_node_or_null("WindlineVista") == null, "Dismissing the lookout restores the world view")
	print("Route Life: %d checks, %d failures" % [_checks, _fails])
	quit(0 if _fails == 0 else 1)
