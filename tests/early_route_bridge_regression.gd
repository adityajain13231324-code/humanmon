extends SceneTree

func _initialize() -> void:
	var route := TownMap.load_file("res://data/maps/route1.json")
	var failures: Array[String] = route.errors.duplicate()
	for y in [19, 20]:
		for x in range(29, 39):
			if route.is_blocked(Vector2i(x, y)):
				failures.append("Blocked bridge lane or approach at %s" % Vector2i(x, y))
	for x in [29, 38]:
		if route.is_blocked(Vector2i(x, 21)):
			failures.append("Blocked bank grass at %s" % Vector2i(x, 21))
		if route.rail_blocks_step(Vector2i(x, 20), Vector2i(x, 21)):
			failures.append("Rail extends beyond the bridge at column %d" % x)
	for upper_row in [18, 20]:
		for x in range(30, 38):
			var upper := Vector2i(x, upper_row)
			var lower := upper + Vector2i.DOWN
			if not route.rail_blocks_step(upper, lower) or not route.rail_blocks_step(lower, upper):
				failures.append("Rail can be crossed between %s and %s" % [upper, lower])
	for y in [18, 21]:
		var water := Vector2i(32, y)
		if not route.is_water(water) or not route.is_blocked(water):
			failures.append("Stream water is passable at %s" % water)
	if route.find_path(Vector2i(30, 18), Vector2i(30, 19)) != [Vector2i(29, 18), Vector2i(29, 19), Vector2i(30, 19)]:
		failures.append("Pathfinder does not go around the west rail")
	var cabin_door := Vector2i(17, 20)
	if not route.is_blocked(cabin_door) or not route.warp_at(cabin_door).is_empty():
		failures.append("Survey Cabin must remain closed")
	if route.sign_at(cabin_door) != "route1_survey_cabin" or route.sign_at(Vector2i(15, 21)) != "route1_survey_cabin":
		failures.append("Cabin door and sign must share the closure notice")
	for failure in failures:
		printerr(failure)
	if failures.is_empty():
		print("EARLY ROUTE BRIDGE PASSED")
	quit(0 if failures.is_empty() else 1)
