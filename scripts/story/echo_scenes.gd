class_name EchoScenes
extends RefCounted
## Chapter 6's scenes (docs/CHAPTER6.md). on_enter() runs from the map's arrival code, once the arrival lines are said:
##   echo_archive  first visit (ea_arrival_seen): the Archive goes on for miles, and a white door waits at the top of
##                 the Atrium with five page-shaped slots in it.
## after_pickup() runs when a key pickup is taken: the fifth lost page flies to the white door and opens it
## (ea_door_open), and Jun is waiting there.
## warden_after() is the Echo Warden's fall in the Silent Stacks (the map entry's "after_scene": "echo_warden").

const WARDEN := "es_echo_warden"
const WARDEN_SCENE := "echo_warden"
const MIND := Color("f0c43a")
const PAGES := ["ea_page_reveal", "ea_page_step", "ea_page_smash", "ea_page_still", "ea_page_glow"]
const DOOR_FLAG := "ea_door_open"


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


## How many of the five lost pages you have.
static func pages_found(story: Dictionary) -> int:
	var n := 0
	for p in PAGES:
		n += int(Story.has(story, "pickup_" + p))
	return n


## Called from OverworldScreen._on_enter. Returns true when a scene played.
static func on_enter(main: Node, ow: Control) -> bool:
	var map: TownMap = ow.get("map")
	if map == null:
		return false
	var story := _story(main)
	if map.id == "echo_archive" and not Story.has(story, "ea_arrival_seen"):
		await archive_arrival(main, ow)
		return true
	if map.id == "echo_stacks" and not Story.has(story, "echo_warden_defeated") and not Story.has(story, "es_warden_seen"):
		await stacks_wake(main, ow)
		return true
	return false


static func archive_arrival(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "ea_arrival_seen")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	await _begin(main, ow)
	await _wait(main, 0.4)
	await dialog.say(["(The stairs go up much further than the library is tall.)",
		"(At the top: shelves taller than houses, going on and on, and pages drifting through the air like snow.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(21, 19)) + Vector2(0, -40), 1.4)
	main.call("sfx", "ch6_page")
	await dialog.say(["(At the top of the hall stands a tall white door with five empty, page-shaped slots in it.)",
		"(The book in your bag rustles. Five of its pages are missing, too.)"])
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.9)
	player.show_emote("!", 0.8)
	await _end(main, ow)


## The first step into the Silent Stacks: blank pages lift off the shelves and fold into the Echo Warden. It has no
## face; then it draws one, and the face is yours (it flashes your hero's look). One narration line.
static func stacks_wake(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "es_warden_seen")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var warden: Actor = (ow.get("npcs") as Dictionary).get(WARDEN)
	var quick := _quick(main)
	await _begin(main, ow)
	if warden != null:
		if not quick:
			warden.modulate = Color(1, 1, 1, 0)
		await ow.call("pan_camera", warden.position + Vector2(0, -24), 1.6)
		if not quick:
			main.call("sfx", "ch6_page")
			var form := warden.create_tween()
			form.tween_property(warden, "modulate", Color(2.0, 2.0, 2.0, 0.6), 0.9)
			form.tween_property(warden, "modulate", Color.WHITE, 0.5)
			await form.finished
			main.call("sfx", "story_boss")
			ow.set("cam_shake", 3.5)
			await ow.call("screen_flash", 0.5, 0.45)
	await dialog.say(["(The blank pages lift off the shelves and fold into a tall, pale shape. It has no face. Then it draws one: yours.)"])
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.8)
	player.show_emote("!", 0.7)
	await _end(main, ow)


## After a key pickup: the fifth page opens the white door. Returns true when the scene played.
static func after_pickup(main: Node, ow: Control) -> bool:
	var map: TownMap = ow.get("map")
	var story := _story(main)
	if map == null or map.id != "echo_archive" or Story.has(story, DOOR_FLAG):
		return false
	var dialog: DialogueBox = ow.get("dialog")
	var n := pages_found(story)
	if n < PAGES.size():
		await dialog.say(["(%d of the five pages. The book feels a little heavier.)" % n])
		return false
	var player: Actor = ow.get("player")
	await _begin(main, ow)
	await dialog.say(["(All five pages tug out of the book at once and fly off down the hall.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(21, 18)) + Vector2(0, -40), 1.2)
	main.call("sfx", "ch6_page")
	Story.set_flag(story, DOOR_FLAG)
	ow.call("_place_npcs_for_flags")
	await ow.call("screen_flash", 0.5, 0.4)
	await dialog.say(["(One by one they slot into the white door. It swings open without a sound.)",
		"(Someone is already standing in front of it.)"])
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.9)
	await _end(main, ow)
	return true


# ------------------------------------------------------------------ the Echo Warden falls, the Mind Stone wakes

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
	var at := warden.position if warden != null else Actor.feet(Vector2i(11, 6))
	await _begin(main, ow)
	player.face("up")
	await ow.call("pan_camera", (at + player.position) / 2.0 + Vector2(0, -20), 0.8)
	main.call("sfx", "ch6_echo")
	await dialog.say(said)
	if warden != null:
		if not quick:
			var fade := warden.create_tween().set_parallel()
			fade.tween_property(warden, "modulate", Color(1.6, 1.5, 1.0, 0.0), 0.9)
			fade.tween_property(warden, "scale", Vector2(0.6, 1.4), 0.9).set_trans(Tween.TRANS_SINE)
			await fade.finished
		warden.hide()
	main.call("sfx", "ch6_page")
	await dialog.say(["(The Warden comes apart into blank pages. As they fall, words run back onto them, line by line.)"])
	await WardenScenes.stone_light(main, ow, at + Vector2(0, -16), player, quick, MIND)
	await SixStonesScene.play(main, ow, player, quick)   # all six light in the order you woke them, then pour in
	if quick:
		main.call("sfx", "charge")
	await dialog.say(info.get("lines", []))
	ow.call("_refresh_overlays", true)
	await dialog.say(["(On the lectern, fresh ink: a blank page with a single line drawn across it.)"])
	await _end(main, ow)
	ow.call("_place_npcs_for_flags")
