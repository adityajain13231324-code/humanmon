class_name CreatorScenes
extends RefCounted
## The hidden Creator boss (docs/CREATOR_BOSS.md). Once every boss in the story so far has fallen (UNLOCK_FLAGS), the
## game console in your bedroom turns itself on. PRESS START and you step into the Margin: a sketchbook page
## outside the drawn world, where the one who drew it is waiting at his desk. His lines are spoken by
## CreatorVoice (the owner's recordings when they're in; the words always show).
##
## OverworldScreen calls: `handles`/`use` for signs, `meet` when you talk to him, `on_enter` when a map opens and
## `waiting`/`after` after his battle.

const MAP := "the_margin"
const ACTOR := "margin_creator"
const FLAG := "creator_defeated"
const SEEN_FLAG := "margin_seen"
const SCENE := "creator"
const DESK := Vector2i(9, 2)
## The bosses that must fall first. When a new chapter adds a final boss, add its flag here (and to the Journal's
## "the_last_page" quest in tools/add_creator_boss_data.py), so the Creator stays the very last challenge.
const UNLOCK_FLAGS := ["clock_warden_defeated", "warden_echoes_won", "pagoda_cleared", "cs_viktor_won"]
const REWARD := {"revive_shard": 3, "star_salve": 2, "power_tonic": 2}


static func _story(main: Node) -> Dictionary:
	return (main.get("progress") as Dictionary).get("story", {})


static func _quick(main: Node) -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


static func unlocked(story: Dictionary) -> bool:
	for f: String in UNLOCK_FLAGS:
		if not Story.has(story, f):
			return false
	return true


## Says one of his lines: plays the recording (if it's in) and shows his words with his portrait.
static func speak(main: Node, dialog: DialogueBox, id: String) -> void:
	CreatorVoice.play(main, id)
	await dialog.say([CreatorVoice.dialog_line(id)])
	CreatorVoice.stop()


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


# ------------------------------------------------------------------ the console in your bedroom

static func handles(sign_id: String, main: Node) -> bool:
	return sign_id == "bedroom_tv" and unlocked(_story(main))


static func use(_sign_id: String, main: Node, ow: Control) -> void:
	var dialog: DialogueBox = ow.get("dialog")
	var story := _story(main)
	if Story.has(story, FLAG):
		await dialog.say(["(The console shows the title screen. In the corner, a tiny gold pen is drawing little stars.)"])
	else:
		main.call("sfx", "charge")
		await dialog.say([
			"(Your game console is on. You didn't leave it on.)",
			"(On the screen is your room, seen from above. You, standing in it. And a blinking line of text:)",
			"PRESS START",
		])
	var choice := await dialog.choose(["PRESS START", "NOT NOW"], 1, "Press START?")
	if choice != 0:
		await dialog.say(["(The words keep blinking. They can wait.)"])
		return
	main.call("sfx", "menu_select")
	if not _quick(main):
		await ow.call("screen_flash", 0.6, 0.5)
	await ow.call("_warp", {"to": MAP, "spawn": "entrance", "quiet": true})


# ------------------------------------------------------------------ the Margin

## The first time you step into the Margin: a look around, and the figure at the desk. True when it played.
static func on_enter(main: Node, ow: Control) -> bool:
	var map: TownMap = ow.get("map")
	var story := _story(main)
	if map == null or map.id != MAP or Story.has(story, SEEN_FLAG):
		return false
	Story.set_flag(story, SEEN_FLAG)
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	await _begin(main, ow)
	await dialog.say([
		"(You're standing on paper. A huge sheet of it, with faint blue squares.)",
		"(The edges of the page just... stop. Past them there's nothing at all. Pencil lines reach out into it and give up.)",
	])
	await ow.call("pan_camera", Actor.feet(DESK) + Vector2(0, 24), 1.2)
	await dialog.say([
		"(At the top of the page there's a desk. A lamp, a computer, stacks of drawings.)",
		"(Someone in a long hooded coat stands at it, drawing. The coat is stitched together from crumpled pages.)",
		"(They haven't noticed you. Or they're pretending not to.)",
	])
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.9)
	await _end(main, ow)
	ow.set("busy", false)
	return true


## Talking to him. True when this took over the talk (it always does for him).
static func meet(main: Node, ow: Control, a: Actor) -> bool:
	if a.actor_id != ACTOR:
		return false
	var story := _story(main)
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	if Story.has(story, FLAG):
		a.face(TownMap.dir_name(_toward(player.cell - a.cell)))
		await speak(main, dialog, "creator_after")
		await dialog.say(["(He goes back to his drawing. The pen scratches louder than it should.)"])
		a.face("up")
		ow.set("busy", false)
		return true
	await _begin(main, ow)
	await ow.call("pan_camera", (a.position + player.position) / 2.0 + Vector2(0, -20), 0.6)
	await dialog.say(["(The figure stops drawing. The pen hangs in the air.)"])
	main.call("sfx", "charge")
	a.face(TownMap.dir_name(_toward(player.cell - a.cell)))
	a.show_emote("...", 0.8)
	await speak(main, dialog, "creator_intro_1")
	await dialog.say(["(Two points of gold light look out from under the hood. They don't blink.)"])
	await dialog.say(["(He lifts the gold pen. It's as tall as he is. Every line on the page leans toward it.)"])
	await speak(main, dialog, "creator_intro_2")
	var party: Array = story.get("party", [])
	var choice := 1
	if not party.is_empty():
		choice = await dialog.choose(["YES", "NOT YET"], 1, "Face the Creator?", CreatorVoice.SPEAKER)
	if choice != 0:
		await speak(main, dialog, "creator_not_yet")
		a.face("up")
		await _end(main, ow)
		ow.set("busy", false)
		return true
	# his copies come in at full strength, so he fills your team back in first: a fair fight
	ow.call("_heal_team")
	await dialog.say(["(He flicks the pen. Your team's wounds fill back in, like ink soaking into paper.)",
		"(Then the ink keeps moving. It pools at his feet and starts to take the shape of your team.)"])
	if not (ow.call("_save") as String).is_empty():
		await dialog.say(["The challenge could not be saved. Try again when saving is available."])
		a.face("up")
		await _end(main, ow)
		ow.set("busy", false)
		return true
	await ow.call("begin_route_trial", a)
	return true


static func waiting(main: Node) -> bool:
	return str(((main.get("story_session") as Dictionary).get("after_scene", {}) as Dictionary).get("kind", "")) == SCENE


## After you beat him: he sits down on the floor of his own page, laughing, and gives you the rest of the story.
static func after(main: Node, ow: Control) -> void:
	var story_session: Dictionary = main.get("story_session")
	var info: Dictionary = story_session.get("after_scene", {})
	story_session.erase("after_scene")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var a: Actor = (ow.get("npcs") as Dictionary).get(ACTOR)
	if dialog == null or player == null:
		return
	await _begin(main, ow)
	if a != null:
		await ow.call("pan_camera", (a.position + player.position) / 2.0 + Vector2(0, -20), 0.6)
		a.face(TownMap.dir_name(_toward(player.cell - a.cell)))
	await dialog.say([
		"(The pages stop spinning and drift down like snow.)",
		"(The ink around him settles. The red in his eyes dims to a low ember. He is already sketching the rematch.)",
	])
	await speak(main, dialog, "creator_after")
	await dialog.say([
		"(Without looking up, he flicks a handful of supplies across the floor to you.)",
	])
	var story := _story(main)
	var bag: Dictionary = story.get_or_add("bag", {})
	for k: String in REWARD:
		var before := int(bag.get(k, 0))
		bag[k] = mini(before + int(REWARD[k]), 99)
		main.call("item_toast", k, int(bag[k]) - before)
	if not bool(main.call("jingle", "item_jingle")):
		main.call("sfx", "item_get")
	var lines: Array = info.get("lines", [])
	if not lines.is_empty():
		await dialog.say(lines)
	await dialog.say(["(Behind you, the HOME screen glows. Your room is waiting on the other side.)"])
	if a != null:
		a.face("up")
	await _end(main, ow)


static func _toward(d: Vector2i) -> Vector2i:
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))
