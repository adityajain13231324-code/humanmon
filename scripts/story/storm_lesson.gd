class_name StormLesson
extends RefCounted
## Valgrim's lesson on the Windline Ropeway (Chapter 2). The first time you ride up to Skystep Haven, a storm
## rolls in halfway and the car stops. A huge figure flies past in the clouds; your partner blasts him from the
## window, and he turns: Valgrim, the Storm Unbound, an old storm god of the high north. He tears into your team
## with screen-filling supers (StormGodFX) until Storm's End takes everyone (BattleEngine.STORM_LESSON). Then he
## hovers by the car, tells you what the fight was for, heals the team with his light and leaves. The sky clears
## and the ride finishes at the Haven.
##
## ride_up() plays the first half (RopewayRide storm "ambush") and starts the battle; main.story_battle_done calls
## finish(); the overworld calls arrival() when the ridge station loads again, which plays the second half
## (RopewayRide storm "after") and arrives at the Haven.

const FLAG := "valgrim_lesson_done"
const PENDING := "storm_lesson_after"     # story_session key: the ride entry to finish after the battle
const POSES := "res://assets/battle/sheets/valgrim_poses.png"
const NAME := "Valgrim"
const PORTRAIT := "valgrim"
const ACCENT := Color("6ff0ff")


static func _story(main: Node) -> Dictionary:
	return (main.get("progress") as Dictionary).get("story", {})


## True for the first ride UP once the ropeway runs (and only with a team to fight with).
static func should_ambush(main: Node, entry: Dictionary) -> bool:
	var story := _story(main)
	return bool(entry.get("up", true)) and not Story.has(story, FLAG) \
		and not (story.get("party", []) as Array).is_empty() and ResourceLoader.exists(POSES)


static func _partner(main: Node) -> Dictionary:
	var story := _story(main)
	var party: Array = story.get("party", [])
	var content: ContentDB = main.get("content")
	if party.is_empty() or content == null or not content.characters.has(str(party[0])):
		return {"name": "Your partner", "color": Color("ffd54a")}
	var def: CharacterDef = content.get_character(str(party[0]))
	return {"name": def.name, "color": Stones.color(def.stone)}


static func _ride(main: Node, ow: Control, entry: Dictionary, mode: String) -> RopewayRide:
	var ride := RopewayRide.new()
	ride.up = true
	ride.storm = mode
	ride.quick = bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	ride.main = main
	ride.valgrim_poses = load(POSES)
	ride.partner_color = Color(_partner(main)["color"])
	var player: Actor = ow.get("player")
	if player != null and player.sprite != null:
		ride.player_tex = player.sprite.texture
	ow.add_child(ride)
	ow.move_child(ride, -1)
	var dialog: Control = ow.get("dialog")
	if dialog != null:
		ow.move_child(dialog, -1)   # the lines show over the ride
		dialog.z_index = ride.z_index + 1
		ride.tree_exited.connect(func(): if is_instance_valid(dialog): dialog.z_index = 0)
	return ride


## The first half: the storm, Valgrim, the blast, his answer. Ends by starting the battle.
static func ride_up(main: Node, ow: Control, entry: Dictionary) -> void:
	var dialog: DialogueBox = ow.get("dialog")
	var story := _story(main)
	var partner := str(_partner(main)["name"])
	dialog.portrait_overrides[NAME] = PORTRAIT
	dialog.portrait_overrides["???"] = PORTRAIT
	if bool(main.call("has_music", "ropeway_ride")):
		main.call("music", "ropeway_ride", 0.6)
	var ride := _ride(main, ow, entry, "ambush")
	while true:
		var b: String = await ride.beat
		match b:
			"spotted":
				main.call("music", "", 1.0)
				await dialog.say([
					"%s: Someone's out there. Flying. Hang on!" % partner,
				])
			"hit":
				# his own lines (the owner's recordings when they're in; the words always show)
				for id: String in ["valgrim_ambush", "valgrim_intro", "valgrim_brace"]:
					await ValgrimVoice.speak(main, dialog, id)
			"battle":
				break
		ride.resume()
	(main.get("story_session") as Dictionary)[PENDING] = entry.duplicate()
	var flash: ColorRect = ow.get("_flash")
	if flash != null:
		flash.color = Color(1, 1, 1, 1)
	ride.queue_free()
	if flash != null:
		var tw := ow.create_tween()
		tw.tween_property(flash, "color", Color(0.05, 0.06, 0.16, 1.0), 0.35)
		await tw.finished
	# a storm-dark backdrop behind his name card (the map stays hidden until the battle)
	var dark := ColorRect.new()
	dark.color = Color(0.05, 0.06, 0.16, 1.0)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ow.add_child(dark)
	ow.move_child(dark, -1)
	await ow.call("boss_splash", "valgrim", NAME, "Lv %d  ·  The Storm Unbound" % BattleEngine.STORM_LESSON_LEVEL, ACCENT)
	main.call("start_storm_lesson")


## Back from the battle (win, lose or anything else): the lesson is done, the team is healed in the scene that
## follows (and already in the save, so quitting now can't leave you stuck with a fainted team).
static func finish(main: Node) -> void:
	var story := _story(main)
	Story.set_flag(story, FLAG)
	Story.clear_party_hp(story)


static func waiting(main: Node) -> bool:
	return (main.get("story_session") as Dictionary).has(PENDING)


## The second half, when the ridge station loads again after the battle. True when it played (the map changes).
static func arrival(main: Node, ow: Control) -> bool:
	if not waiting(main):
		return false
	var entry: Dictionary = (main.get("story_session") as Dictionary)[PENDING]
	(main.get("story_session") as Dictionary).erase(PENDING)
	var dialog: DialogueBox = ow.get("dialog")
	var story := _story(main)
	dialog.portrait_overrides[NAME] = PORTRAIT
	ow.call("_suspend_movement")
	var hud: Control = ow.get("hud")
	if hud != null:
		hud.visible = false
	main.call("music", "", 0.5)
	var ride := _ride(main, ow, entry, "after")
	while true:
		var b: String = await ride.beat
		match b:
			"talk":
				await ValgrimVoice.speak(main, dialog, "valgrim_mercy")
				await dialog.say(["Tip: GUARD halves a big hit. Use it when a foe is charging up."])
			"heal":
				Story.clear_party_hp(story)
				await dialog.say(["A soft blue light fills the car. Your whole team is healed!"])
				await ValgrimVoice.speak(main, dialog, "valgrim_farewell")
				break
		ride.resume()
	ride.resume()
	if bool(main.call("has_music", "ropeway_ride")):
		main.call("music", "ropeway_ride", 0.6)
	await ride.finished
	var flash: ColorRect = ow.get("_flash")
	if flash != null:
		flash.color.a = 1.0
	ride.queue_free()
	Story.set_flag(story, "rode_ropeway")
	await ow.call("_warp", {"to": str(entry.get("to", "skystep_haven")), "spawn": str(entry.get("spawn", "from_ropeway")), "quiet": true})
	return true
