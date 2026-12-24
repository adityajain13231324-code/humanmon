class_name LanternScenes
extends RefCounted
## Chapter 4's arrivals (docs/CHAPTER4.md). on_enter() runs from the map's arrival code, once the arrival lines are said:
##   mire_path    first visit: the bottom of the Drowned Stair, the smell of the marsh, a camp fire in the fog.
##   lanternwick  first visit (lw_arrival_seen): the camera runs over the stilt houses at dusk, half the lanterns grey,
##                and Granny Oona tells you what a dying lantern takes with it.


static func _story(main: Node) -> Dictionary:
	return (main.get("progress") as Dictionary).get("story", {})


static func _quick(main: Node) -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


static func _wait(main: Node, seconds: float) -> void:
	await main.get_tree().create_timer(0.05 if _quick(main) else seconds).timeout


static func _begin(main: Node, ow: Control) -> void:
	ow.set("busy", true)
	ow.call("_suspend_movement")
	main.call("ambience_hush")
	await ow.call("cinema_bars", true)


static func _end(main: Node, ow: Control) -> void:
	main.set("ambience_hushed", false)
	await ow.call("cinema_bars", false)
	await ow.call("release_camera", 0.5)
	ow.call("_save")


const LIGHTS := ["lw_lost_light_1", "lw_lost_light_2", "lw_lost_light_3"]


## After a talk sets flags: once all three lost lights are found, "lw_lights_found" (Jun's memory and the way home).
static func after_flags(story: Dictionary) -> void:
	if not Story.has(story, "lw_lights_found") and LIGHTS.all(func(f: String) -> bool: return Story.has(story, f)):
		Story.set_flag(story, "lw_lights_found")


static func lights_found(story: Dictionary) -> int:
	return LIGHTS.filter(func(f: String) -> bool: return Story.has(story, f)).size()


## Called from OverworldScreen._on_enter. Returns true when a scene played.
static func on_enter(main: Node, ow: Control) -> bool:
	var map: TownMap = ow.get("map")
	if map == null:
		return false
	var story := _story(main)
	match map.id:
		"mire_path":
			if not Story.has(story, "mire_arrival_seen"):
				await mire_arrival(main, ow)
				return true
		"lanternwick":
			if not Story.has(story, "lw_arrival_seen"):
				await town_arrival(main, ow)
				return true
		"mirror_grove_hall":
			if not Story.has(story, "mh_entered"):
				Story.set_flag(story, "mh_entered")
				var dialog: DialogueBox = ow.get("dialog")
				ow.set("busy", true)
				await dialog.say(["At the bottom of the stairs, the trees give way to glass. A whole wall of it, floor to ceiling.",
					"On the other side, someone takes a step when you do. Your Reflection. Except it's a little late."])
				ow.set("busy", false)
				return true
	return false


static func mire_arrival(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "mire_arrival_seen")
	var dialog: DialogueBox = ow.get("dialog")
	await _begin(main, ow)
	await _wait(main, 0.4)
	await dialog.say(["(The stair ends in reeds and black water. Boardwalks run off into the mist.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(21, 7)) + Vector2(0, -20), 1.2)
	await dialog.say(["(Down on the little island, someone has a fire going.)"])
	await _end(main, ow)


static func town_arrival(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "lw_arrival_seen")
	Story.note_visit(story, "lanternwick")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	await _begin(main, ow)
	await _wait(main, 0.4)
	await dialog.say(["(Lanternwick. A whole town standing on stilts over the water, lit by lanterns.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(23, 11)) + Vector2(0, -40), 1.6)
	await dialog.say(["(In the square, an old tree holds six big lanterns. Some of them glow in the colours of your Stones.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(7, 7)) + Vector2(0, -30), 1.4)
	await dialog.say(["(But all over town, lanterns hang grey and cold. Half of them, maybe more.)"])
	var oona: Actor = (ow.get("npcs") as Dictionary).get("lw_oona")
	if oona != null:
		await ow.call("pan_camera", oona.position + Vector2(0, -20), 1.0)
		await dialog.say([
			"Another one went out last night. Old Sedge's. This morning he couldn't tie a knot he's tied for sixty years.",
			"Every lantern here is somebody, you see. When one goes grey, its person forgets something.",
			"It started the night that star fell. Come and see me by the Lantern Hall, traveller."], "Granny Oona")
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.9)
	player.show_emote("...", 0.8, 30.0)
	await dialog.say(["(Your gauntlet gives a small, warm pulse. The orange Stone on it, still dim, flickers once.)"])
	await _end(main, ow)
