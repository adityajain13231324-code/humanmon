class_name LanternScenes
extends RefCounted
## Chapter 4's arrivals (docs/CHAPTER4.md). on_enter() runs from the map's arrival code, once the arrival lines are said:
##   mire_path    first visit: the bottom of the Drowned Stair, the smell of the marsh, a camp fire in the fog.
##   lanternwick  first visit (lw_arrival_seen): the camera runs over the stilt houses at dusk, half the lanterns grey,
##                and Granny Oona tells you what a dying lantern takes with it. After the Lantern Warden (lw_relit):
##                every lantern in town lights at once, and Marisol points north to Ironmouth (the Chapter 5 hook).
## warden_after() is the Lantern Warden's fall at its pool (the map entry's "after_scene": "lantern_warden").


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
const WARDEN := "pool_lantern_warden"
const WARDEN_SCENE := "lantern_warden"
const SOUL := Color("e8862a")
## GLOW, the Soul Stone's field power: your own light. In the Fog Maze your lamp never runs down.
## The Lantern Festival: every 7th day, at night, once Lanternwick is relit. Lanternwick and Kogane light up
## (overlays with show_if FESTIVAL_FLAG), the Festival Dancers come out, and the festival song plays.
const FESTIVAL_FLAG := "lw_festival_night"
const FESTIVAL_EVERY := 7


## Sets or clears FESTIVAL_FLAG from the clock, when a map loads.
static func festival_check(story: Dictionary, settings: Dictionary) -> void:
	var on := Story.has(story, "lw_relit") and WorldTime.day(story) % FESTIVAL_EVERY == 0 \
		and WorldTime.night_amount(WorldTime.now(story, settings)) > 0.5
	Story.set_flag(story, FESTIVAL_FLAG, on)


const GLOW_STONE := "soul"
const FLAG_GLOW := "glow_learned"
const GLOW_LEARNED := [
	"You learned GLOW! The Soul Stone's light is yours now.",
	"(Wherever it's dark, you carry your own light. In the Fog Maze, your lamp will never run dry.)",
]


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
			if Story.has(story, "lantern_warden_defeated") and not Story.has(story, "lw_relit"):
				await relight(main, ow)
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


# ------------------------------------------------------------------ the Lantern Warden falls, the town relights

static func waiting(main: Node) -> bool:
	return str(((main.get("story_session") as Dictionary).get("after_scene", {}) as Dictionary).get("kind", "")) == WARDEN_SCENE


static func warden_after(main: Node, ow: Control) -> void:
	var story_session: Dictionary = main.get("story_session")
	var info: Dictionary = story_session.get("after_scene", {})
	story_session.erase("after_scene")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var text: StoryText = ow.get("text")
	if dialog == null or player == null:
		return
	var said: Array = []
	if text != null:
		said = ((text.section("npcs").get(WARDEN, {}) as Dictionary).get("after_battle", []) as Array).duplicate()
	var quick := _quick(main)
	var warden: Actor = (ow.get("npcs") as Dictionary).get(WARDEN)
	var at := warden.position if warden != null else Actor.feet(Vector2i(12, 4))
	await _begin(main, ow)
	player.face("up")
	await ow.call("pan_camera", (at + player.position) / 2.0 + Vector2(0, -20), 0.8)
	main.call("sfx", "hit_weak")
	await dialog.say(said)
	# The mirror face shatters, the stolen lights fly up out of its lantern, and the orange one comes to you.
	if warden != null:
		if not quick:
			var fade := warden.create_tween().set_parallel()
			fade.tween_property(warden, "modulate", Color(1.8, 1.2, 0.7, 0.0), 0.8)
			fade.tween_property(warden, "scale", Vector2(1.3, 0.5), 0.8).set_trans(Tween.TRANS_SINE)
			await fade.finished
		warden.hide()
	main.call("sfx", "ch4_glass_break")
	await dialog.say(["(Its lantern cracks open. Dozens of little lights rise out of it and drift away north, home to Lanternwick.)"])
	await WardenScenes.stone_light(main, ow, at + Vector2(0, -16), player, quick, SOUL)
	main.call("sfx", "charge")
	await ow.call("screen_flash", 0.7, 0.5)
	await dialog.say(info.get("lines", []))
	ow.call("_refresh_overlays", true)
	await dialog.say(["(Where the Warden stood, fresh ink on the altar stone: an iron gate, drawn in a few quick lines.)"])
	await _end(main, ow)
	ow.call("_place_npcs_for_flags")


static func relight(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "lw_relit")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	await _begin(main, ow)
	await _wait(main, 0.3)
	await dialog.say(["(As you step back into town, the little lights from the pool come drifting in over the water...)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(23, 11)) + Vector2(0, -40), 1.4)
	main.call("sfx", "charge")
	ow.call("_refresh_overlays", true)
	await ow.call("screen_flash", 0.5, 0.4)
	await dialog.say(["(...and every lantern in Lanternwick lights at once.)"])
	var oona: Actor = (ow.get("npcs") as Dictionary).get("lw_oona")
	if oona != null:
		await ow.call("pan_camera", oona.position + Vector2(0, -20), 1.0)
		await dialog.say([
			"Oh. Oh! My mother's song. I'd forgotten I ever knew it. Listen to the whole town humming it!",
			"You did this, traveller. Lanternwick won't forget it. That's a promise, and we keep those now."], "Granny Oona")
	var marisol: Actor = (ow.get("npcs") as Dictionary).get("lw_marisol")
	if marisol != null:
		await ow.call("pan_camera", marisol.position + Vector2(0, -20), 1.0)
		await dialog.say([
			"With the fog gone I can see all the way up the river. North, past a wall of old junk, there are sparks at night.",
			"Ironmouth, folk call it. Nobody who rows up there comes back talking sense. When you're ready, my boat's yours."], "Marisol")
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.9)
	await _end(main, ow)
