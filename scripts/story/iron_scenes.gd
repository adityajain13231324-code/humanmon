class_name IronScenes
extends RefCounted
## Chapter 5's scenes (docs/CHAPTER5.md). on_enter() runs from the map's arrival code, once the arrival lines are said:
##   scrap_canyon  first visit: Marisol's punt bumps the landing; up the canyon, a magnet field hums purple.
##   ironmouth     first visit (im_arrival_seen): cranes, sparks, the foundry gate welded shut with ink, and a worker
##                 who forgets a hero's name mid-sentence. After the Iron Warden (foundry_cooled): the furnace goes
##                 quiet, Dagny comes out to say her piece, and Ms. Reed's missing book drops out of your bag (the
##                 Chapter 6 hook).
## warden_after() is the Iron Warden's fall at the crucible (the map entry's "after_scene": "iron_warden").

const WARDEN := "fc_iron_warden"
const WARDEN_SCENE := "iron_warden"
const POWER := Color("a050e0")
const BOOK_FLAG := "reed_book_found"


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


## Called from OverworldScreen._on_enter. Returns true when a scene played.
static func on_enter(main: Node, ow: Control) -> bool:
	var map: TownMap = ow.get("map")
	if map == null:
		return false
	var story := _story(main)
	match map.id:
		"scrap_canyon":
			if not Story.has(story, "sc_arrival_seen"):
				await canyon_arrival(main, ow)
				return true
		"foundry_crucible":
			if not Story.has(story, "iron_warden_defeated") and not Story.has(story, "fc_warden_seen"):
				await crucible_wake(main, ow)
				return true
		"ironmouth":
			if not Story.has(story, "im_arrival_seen"):
				await town_arrival(main, ow)
				return true
			if Story.has(story, "iron_warden_defeated") and not Story.has(story, "foundry_cooled"):
				await cooled(main, ow)
				return true
	return false


static func canyon_arrival(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "sc_arrival_seen")
	var dialog: DialogueBox = ow.get("dialog")
	await _begin(main, ow)
	await _wait(main, 0.4)
	await dialog.say(["(The punt bumps a rusty dock. Red cliffs, scrap everywhere, and a crashed ship half-buried in the sand.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(24, 22)) + Vector2(0, -20), 1.4)
	main.call("sfx", "ch5_magnet")
	await dialog.say(["(Up the canyon, a whole field of purple plates hums. Your gauntlet's empty purple socket buzzes back.)"])
	await _end(main, ow)


static func town_arrival(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "im_arrival_seen")
	Story.note_visit(story, "ironmouth")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	await _begin(main, ow)
	await _wait(main, 0.4)
	await dialog.say(["(Ironmouth. Rail yards, cranes and the smell of hot metal.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(23, 3)) + Vector2(0, -30), 1.6)
	await dialog.say(["(At the top of town, a great iron gate. Black ink has welded it shut, and it's still warm.)"])
	var worker: Actor = (ow.get("npcs") as Dictionary).get("im_worker_a")
	if worker != null:
		await ow.call("pan_camera", worker.position + Vector2(0, -20), 1.0)
		await dialog.say(["My favourite hero's the big green... the big green... huh.", "It's gone. The name's just gone."], "Yard Worker")
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.9)
	player.show_emote("...", 0.8, 30.0)
	await _end(main, ow)


# ------------------------------------------------------------------ the Iron Warden falls, the town cools

## The first step into the Crucible: the ink in the pour stands up into the Iron Warden. The camera drifts to it,
## the ground shakes, its eyes light purple, and the boss boom lands. One narration line.
static func crucible_wake(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "fc_warden_seen")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var warden: Actor = (ow.get("npcs") as Dictionary).get(WARDEN)
	var quick := _quick(main)
	await _begin(main, ow)
	if warden != null:
		await ow.call("pan_camera", warden.position + Vector2(0, -24), 1.6)
		if not quick:
			warden.scale = Vector2(1.0, 0.2)
			warden.modulate = Color(0.3, 0.2, 0.4, 1.0)
			ow.set("cam_shake", 2.0)
			main.call("sfx", "ch5_plate")
			var rise := warden.create_tween()
			rise.tween_property(warden, "scale", Vector2(1.0, 1.08), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			rise.parallel().tween_property(warden, "modulate", Color(1.5, 1.0, 1.8, 1.0), 0.9)
			rise.tween_property(warden, "scale", Vector2.ONE, 0.25)
			rise.parallel().tween_property(warden, "modulate", Color.WHITE, 0.4)
			await rise.finished
			main.call("sfx", "story_boss")
			ow.set("cam_shake", 5.0)
			await ow.call("screen_flash", 0.35, 0.4)
	await dialog.say(["(The ink in the crucible stands up. It wears the shape of a knight, built from everything Ironmouth ever threw away.)"])
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.8)
	player.show_emote("!", 0.7)
	await _end(main, ow)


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
	var at := warden.position if warden != null else Actor.feet(Vector2i(12, 5))
	await _begin(main, ow)
	player.face("up")
	await ow.call("pan_camera", (at + player.position) / 2.0 + Vector2(0, -20), 0.8)
	main.call("sfx", "hit_weak")
	await dialog.say(said)
	if warden != null:
		if not quick:
			var fade := warden.create_tween().set_parallel()
			fade.tween_property(warden, "modulate", Color(1.4, 0.8, 1.8, 0.0), 0.8)
			fade.tween_property(warden, "scale", Vector2(1.3, 0.4), 0.8).set_trans(Tween.TRANS_SINE)
			await fade.finished
		warden.hide()
	main.call("sfx", "ch5_smash")
	await dialog.say(["(The ink drains out of the armour and into the pit. Behind it, the crucible stops pouring.)"])
	await WardenScenes.stone_light(main, ow, at + Vector2(0, -16), player, quick, POWER)
	main.call("sfx", "charge")
	await ow.call("screen_flash", 0.7, 0.5)
	await dialog.say(info.get("lines", []))
	ow.call("_refresh_overlays", true)
	await dialog.say(["(On the crucible's lip, fresh ink: an open book, drawn in a few quick lines.)"])
	await _end(main, ow)
	ow.call("_place_npcs_for_flags")


static func cooled(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "foundry_cooled")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	await _begin(main, ow)
	await _wait(main, 0.3)
	await ow.call("pan_camera", Actor.feet(Vector2i(23, 3)) + Vector2(0, -30), 1.2)
	await dialog.say(["(The glow over the foundry gate fades out. For the first time since the star fell, Ironmouth is quiet.)"])
	var worker: Actor = (ow.get("npcs") as Dictionary).get("im_worker_a")
	if worker != null:
		await ow.call("pan_camera", worker.position + Vector2(0, -20), 1.0)
		await dialog.say(["Hulk! The big green one is HULK! I remember!"], "Yard Worker")
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.9)
	await dialog.say(["Foreman Dagny's voice comes over the yard speakers:",
		"\"Heroes break things. Turns out some of them fix things too. Thank you.\""])
	main.call("sfx", "item_get")
	player.show_emote("!", 0.8)
	Story.set_flag(story, BOOK_FLAG)
	await dialog.say(["(Something heavy slips out of your bag and thumps onto the gravel.)",
		"(An old leather book: LEGEND OF THE SIX STONES. On the cover, six circles round an open hand.)",
		"(It's the book Ms. Reed has been looking for since the day you left Hopewell. Half its pages are blank.)"])
	await _end(main, ow)
