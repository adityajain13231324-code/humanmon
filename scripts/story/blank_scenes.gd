class_name BlankScenes
extends RefCounted
## Chapter 7's scenes (docs/CHAPTER7.md). on_enter() runs from the map's arrival code:
##   comet_hollow  after Ms. Reed's story (reed_book_read), the first visit: the brass device's notch lights white and a
##                 Tear rips open on the north rim (ch7_tear_open). Prof. Hale is there.
##   fading_road   the first look (fr_arrival_seen): colour running out of the world towards the west.
##   hollowmere    the first look (hm_arrival_seen): a whole town drawn in pencil, and its echoes.
##   the_blank     the first step off the page (bl_arrival_seen).
## After Jun's seventh battle (his map entry's "after_scene": "jun_choice"): his crystal speaks, and he breaks it. The
## shard flies into the Tear and holds it open (jun_crystal_broken).
## After the Unwritten ("after_scene": "unwritten"): it comes apart, the six Stones pour their colour back, the First
## Hand's echo thanks you, and you're back in Hollowmere, in full colour (hollowmere_restored).

const UNWRITTEN := "bl_unwritten"
const UNWRITTEN_SCENE := "unwritten"
const JUN := "hm_jun"
const JUN_SCENE := "jun_choice"
const TEAR_FLAG := "ch7_tear_open"
const JUN_FLAG := "jun_crystal_broken"
const RESTORED := "hollowmere_restored"
const WHITE := Color("eef2ff")
const STONE_COLS := [Color("e83a3a"), Color("3a6ae8"), Color("3fae5a"), Color("f08a28"), Color("a050e0"), Color("f0c43a")]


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
	if map.id == "comet_hollow" and Story.has(story, "reed_book_read") and not Story.has(story, TEAR_FLAG):
		await tear_opens(main, ow)
		return true
	if map.id == "fading_road" and not Story.has(story, "fr_arrival_seen"):
		await _narrate(main, ow, "fr_arrival_seen", Vector2i(30, 12), [
			"(On this side of the Tear the grass is still green. Further west it fades, like a picture left in the sun.)",
			"(Far off, the road is just a pencil line on white paper.)"])
		return true
	if map.id == "hollowmere" and not Story.has(story, "hm_arrival_seen"):
		await _narrate(main, ow, "hm_arrival_seen", Vector2i(19, 15), [
			"(A whole town, drawn in pencil. Houses, a well, a square with something brass in the middle. No colour anywhere.)",
			"(Faint people walk about, doing things they did a long time ago.)"])
		return true
	if map.id == "the_blank" and not Story.has(story, "bl_arrival_seen"):
		await _narrate(main, ow, "bl_arrival_seen", Vector2i(12, 7), [
			"(Off the page. White in every direction, and silence so thick it hums.)",
			"(Something tall is waiting in the middle. It has no shape. Then it borrows one.)"])
		return true
	return false


static func _narrate(main: Node, ow: Control, flag: String, look: Vector2i, lines: Array) -> void:
	var story := _story(main)
	Story.set_flag(story, flag)
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	await _begin(main, ow)
	await _wait(main, 0.3)
	await ow.call("pan_camera", Actor.feet(look) + Vector2(0, -24), 1.3)
	await dialog.say(lines)
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.8)
	await _end(main, ow)


## Comet Hollow: the notch on the brass device lights white, and the north rim tears open.
static func tear_opens(main: Node, ow: Control) -> void:
	var story := _story(main)
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var text: StoryText = ow.get("text")
	await _begin(main, ow)
	await _wait(main, 0.3)
	await ow.call("pan_camera", Actor.feet(Vector2i(14, 10)) + Vector2(0, -24), 1.2)
	main.call("sfx", "ch6_echo")
	await dialog.say(["(The brass device is humming. The little notch outside its ring glows white.)"],
		text.npc_name("ch_hale") if text != null else "")
	await dialog.say(["That's it. That's the seventh streak on my camera. It never came from the sky. It came from here.",
		"The notch is the shape of Jun's crystal. Whatever that crystal is, it belongs in this machine."], "Prof. Hale")
	await ow.call("pan_camera", Actor.feet(Vector2i(14, 2)) + Vector2(0, -24), 1.0)
	main.call("sfx", "ch7_tear")
	ow.set("cam_shake", 4.0)
	await ow.call("screen_flash", 0.7, 0.6)
	Story.set_flag(story, TEAR_FLAG)
	ow.call("_refresh_overlays", true)
	await dialog.say(["(The rock at the top of the rim tears like paper. Behind it there is only white.)"])
	await dialog.say(["A Tear. And on the other side... the way the streak went. West.",
		"Go. I'll be right behind you. Remy is already out there with the field kit. I sent him at dawn. Don't tell him I said he was brave."], "Prof. Hale")
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.8)
	player.show_emote("!", 0.7)
	await _end(main, ow)


# ------------------------------------------------------------------ Jun's choice

static func waiting(main: Node) -> bool:
	var kind := str(((main.get("story_session") as Dictionary).get("after_scene", {}) as Dictionary).get("kind", ""))
	return kind == JUN_SCENE or kind == UNWRITTEN_SCENE


static func after(main: Node, ow: Control) -> void:
	var story_session: Dictionary = main.get("story_session")
	var info: Dictionary = story_session.get("after_scene", {})
	story_session.erase("after_scene")
	if str(info.get("kind", "")) == JUN_SCENE:
		await jun_choice(main, ow)
	else:
		await unwritten_falls(main, ow, info)


static func jun_choice(main: Node, ow: Control) -> void:
	var story := _story(main)
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var jun: Actor = (ow.get("npcs") as Dictionary).get(JUN)
	var quick := _quick(main)
	await _begin(main, ow)
	var at := jun.position if jun != null else Actor.feet(Vector2i(19, 5))
	await ow.call("pan_camera", (at + player.position) / 2.0 + Vector2(0, -20), 0.8)
	await dialog.say(["(Jun's crystal floats up out of his pocket. It glows so white it hurts to look at.)"])
	main.call("sfx", "ch6_echo")
	await dialog.say(["\"Open the Tear. I'll write you a story where you always win.\""], "???")
	await dialog.say(["[worried] ...Every battle. Every single one. I'd never lose again."], "Jun")
	if jun != null:
		jun.show_emote("...", 1.0)
	await _wait(main, 0.6)
	await dialog.say(["[angry] No. I'd rather lose for real.", "(Jun grabs the crystal and snaps it in half.)"], "Jun")
	main.call("sfx", "ch5_smash")
	ow.set("cam_shake", 3.5)
	await ow.call("screen_flash", 0.8, 0.5)
	if jun != null and not quick:
		var back := jun.create_tween()
		back.tween_property(jun, "modulate", Color(1.5, 1.5, 1.5), 0.25)
		back.tween_property(jun, "modulate", Color.WHITE, 0.6)
		await back.finished
	await dialog.say(["(Colour rushes back into Jun's heroes, brighter than you've ever seen them.)",
		"(Half of the crystal drifts up into the Tear and lodges in it like a doorstop. The white inside goes quiet.)"])
	Story.set_flag(story, JUN_FLAG)
	await ow.call("pan_camera", Actor.feet(Vector2i(19, 3)) + Vector2(0, -30), 0.9)
	main.call("sfx", "ch7_tear")
	await dialog.say(["It's open. It'll stay open while I hold the other half. Go. I'll hold the door."], "Jun")
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.8)
	await _end(main, ow)


# ------------------------------------------------------------------ the Unwritten falls

static func unwritten_falls(main: Node, ow: Control, info: Dictionary) -> void:
	var story := _story(main)
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var text: StoryText = ow.get("text")
	var quick := _quick(main)
	var foe: Actor = (ow.get("npcs") as Dictionary).get(UNWRITTEN)
	var at := foe.position if foe != null else Actor.feet(Vector2i(12, 6))
	var said: Array = []
	if text != null:
		said = ((text.section("npcs").get(UNWRITTEN, {}) as Dictionary).get("after_battle", []) as Array).duplicate()
	await _begin(main, ow)
	player.face("up")
	await ow.call("pan_camera", (at + player.position) / 2.0 + Vector2(0, -20), 0.8)
	await dialog.say(said)
	if foe != null:
		if not quick:
			var fade := foe.create_tween().set_parallel()
			fade.tween_property(foe, "modulate", Color(2.0, 2.0, 2.2, 0.0), 1.2)
			fade.tween_property(foe, "scale", Vector2(1.4, 0.5), 1.2).set_trans(Tween.TRANS_SINE)
			await fade.finished
		foe.hide()
	main.call("sfx", "ch7_rewrite")
	for k in range(6):
		if quick:
			break
		await WardenScenes.stone_light(main, ow, at + Vector2(cos(k * TAU / 6.0) * 30.0, sin(k * TAU / 6.0) * 18.0 - 16.0), player, quick, STONE_COLS[k])
	await dialog.say(["(Six colours pour out of your gauntlet, into the white. Where they touch it, things come back: grass, stone, sky.)"])
	if quick:
		main.call("sfx", "charge")
	await _wait(main, 0.4)
	await dialog.say(["(Someone is standing beside you. A figure in a travelling coat, faint as an echo, one hand glowing six colours.)"])
	await dialog.say(["\"I shut the door and waited. You opened it and won. Thank you, next hand.\"",
		"\"Keep it. The story, I mean. It's yours now.\""], "The First Hand")
	await dialog.say(["(The figure smiles, and is gone.)"])
	Story.set_flag(story, RESTORED)
	await ow.call("screen_flash", 0.9, 0.9)
	await _end(main, ow)
	var pend: Array = (main.get("story_session") as Dictionary).get_or_add("pending", [])
	pend.append("(Hollowmere is drawn in full colour. The echoes look down at their own hands, and laugh.)")
	await ow.call("_warp", {"to": "hollowmere", "spawn": "from_blank", "quiet": true})
