class_name RivalScenes
extends RefCounted
## Jun, the rival (LORE_AND_OVERHAUL_PLAN.txt 1.3). Chapter 1: he watched Goku's spar from the north
## stairs of the Route 1 fork, walks up to you once Goku has gone and battles you straight away.
## Win or lose, the story goes on (a FireRed rival battle): the shard on his chest flickers, he
## leaves, and the fork is free again. This battle also teaches TRANSFORM: when his shard flares, your
## gauntlet answers, the battle screen walks you through SPECIAL > TRANSFORM (free the first time), and
## from then on Transform stays unlocked ("transform_unlocked").
##
## Flow: overworld_screen asks should_approach() after entering the fork and after each step.
## approach() plays the scene and starts the battle through main.start_story_battle(). main's
## _finish_route_trial() sets "<rival>_done" (and "<rival>_won" on a win) and leaves
## story_session["rival_departing"] = result, so depart() runs his goodbye when the map comes back.

const ACTOR := "rival_jun"
const NAME := "Jun"
const MAP := "route1_fork"
const AFTER_FLAG := "route1_spar_complete"      # he shows up once Goku's spar is over
const RIVAL_ID := "rival_jun_1"                  # flags rival_jun_1_done / rival_jun_1_won
const DONE_FLAG := RIVAL_ID + "_done"
const WON_FLAG := RIVAL_ID + "_won"
const LEVEL := 6
const PRIZE := 400
const STAIRS := Vector2i(23, 6)                 # where he walks off to
const ACCENT := Color("cfd6e6")                  # the shard's cold silver

## His lead hero hits your starter for double damage (like a classic rival); the second one is
## there so he really has a team. Encounter ids live in data/encounters/encounters.json.
const ENCOUNTERS := {
	"iron_man": "rival_jun_1_vs_iron_man",          # Flash (Time beats Mind) + Edward Elric
	"captain_america": "rival_jun_1_vs_captain_america",  # Edward Elric (Reality beats Soul) + Batman
	"thor": "rival_jun_1_vs_thor",                  # Batman (Mind beats Power) + Flash
}


static func encounter_for(story: Dictionary) -> String:
	return str(ENCOUNTERS.get(str(story.get("starter", "")), ENCOUNTERS["iron_man"]))


static func should_approach(main: Node, ow: Control) -> bool:
	var map: TownMap = ow.get("map")
	var player: Actor = ow.get("player")
	var npcs: Dictionary = ow.get("npcs")
	if map == null or player == null or map.id != MAP or not npcs.has(ACTOR):
		return false
	var story: Dictionary = main.get("progress").get("story", {})
	var session: Dictionary = ow.get("session")
	var story_session: Dictionary = main.get("story_session")
	return Story.has(story, AFTER_FLAG) and not Story.has(story, DONE_FLAG) \
		and not (story.get("party", []) as Array).is_empty() and sees(npcs[ACTOR].cell, player.cell) \
		and not bool(session.get("rival_scene_running", false)) and not bool(main.get("route1_spar_departing")) \
		and str(story_session.get("rival_departing", "")) == ""


## Jun spots you like a trainer does, only when you're close: in the few rows below the stairs where
## he stands (so he's on screen), or right next to him. Never from across the map.
static func sees(jun: Vector2i, you: Vector2i) -> bool:
	var d := you - jun
	return (absi(d.x) <= 4 and d.y >= 1 and d.y <= 5) or absi(d.x) + absi(d.y) <= 2


## True while his goodbye is waiting to play (keeps him on the map after the battle).
static func departing(main: Node) -> bool:
	return str((main.get("story_session") as Dictionary).get("rival_departing", "")) != ""


## Jun spots you from the stairs, walks over, talks, and the battle starts. Returns true once it has.
static func approach(main: Node, ow: Control) -> bool:
	if not should_approach(main, ow):
		return false
	var story: Dictionary = main.get("progress")["story"]
	var session: Dictionary = ow.get("session")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var jun: Actor = (ow.get("npcs") as Dictionary)[ACTOR]
	session["rival_scene_running"] = true
	ow.set("busy", true)
	ow.call("_suspend_movement")
	dialog.portrait_overrides[NAME] = ACTOR
	var who := str(story.get("name", Story.DEFAULT_NAME))
	var quick := bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	var tree := main.get_tree()
	main.call("ambience_hush")
	await ow.call("cinema_bars", true)
	await ow.call("pan_camera", jun.position + Vector2(0, -24), 0.9)
	jun.face("down")
	jun.show_emote("!")
	main.call("sfx", "alert")
	await tree.create_timer(0.3 if quick else 0.7).timeout
	await dialog.say(["[smug] So YOU'RE the one with the gauntlet."], NAME)
	await ow.call("walk_up_to_player", jun)   # the camera glides along with him (see walk_up_to_player)
	await ow.call("pan_camera", (jun.position + player.position) / 2.0 + Vector2(0, -16), 0.35)
	await dialog.say([
		"Jun: I watched the whole thing from the stairs.",
		"Jun: [angry] He went easy on you. He didn't go easy on ME.",
		"%s: ...Who are you?" % who,
		"Jun: Jun. I live up on the hill above Hopewell. Same star, same night as you.",
		"Jun: [smug] Except I caught the piece nobody else saw fall.",
	])
	# The seventh shard answers the gauntlet: a cold white flicker.
	main.call("sfx", "charge")
	ow.set("cam_shake", 0.0 if quick else 3.0)
	await ow.call("screen_flash", 0.55, 0.45)
	await dialog.say([
		"(A colourless crystal on a cord around Jun's neck glints with cold white light.)",
		"Jun: [determined] Six Stones on your wrist, and every one of them asleep. Mine doesn't sleep.",
		"Jun: [smug] Let's see what that gauntlet's actually worth.",
	])
	if not is_instance_valid(ow) or main.get("current") != ow or not is_instance_valid(jun):
		session["rival_scene_running"] = false
		main.set("ambience_hushed", false)
		return false
	story["pos"] = [player.cell.x, player.cell.y]
	story["facing"] = player.facing
	ow.call("_save")
	var enc := encounter_for(story)
	var content: ContentDB = main.get("content")
	var edef := content.get_encounter(enc)
	if edef != null and not edef.enemy_ids.is_empty():
		await ow.call("boss_splash", edef.enemy_ids[0], NAME, "Rival  ·  %d heroes  ·  Lv %d" % [edef.enemy_ids.size(), LEVEL], ACCENT)
	await ow.call("_encounter_transition", jun, Color("d8dce8"), 2, 0.6, false)
	session["rival_scene_running"] = false
	main.call("start_story_battle", enc, LEVEL, ACTOR, {
		"flag": WON_FLAG,
		"rival": RIVAL_ID,
		"prize": PRIZE,
		"background": "route1_spar",
		"tutorial": "transform",   # his shard wakes your gauntlet's power: the battle teaches TRANSFORM
		"special_lesson": true,    # and he shows the first SPECIAL MOVE anyone uses on you
	})
	return true


## After the battle: Jun stands next to you, says his piece (it depends on who won), the shard
## hurts him, and he walks off toward the north stairs and is gone.
static func depart(main: Node, ow: Control) -> void:
	var story_session: Dictionary = main.get("story_session")
	var result := str(story_session.get("rival_departing", ""))
	if result == "":
		return
	var npcs: Dictionary = ow.get("npcs")
	var jun: Actor = npcs.get(ACTOR)
	var player: Actor = ow.get("player")
	var dialog: DialogueBox = ow.get("dialog")
	if jun == null or player == null or dialog == null:
		story_session.erase("rival_departing")
		return
	ow.set("busy", true)
	dialog.portrait_overrides[NAME] = ACTOR
	var story: Dictionary = main.get("progress")["story"]
	var who := str(story.get("name", Story.DEFAULT_NAME))
	var quick := bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	var tree := main.get_tree()
	var spot := jun.cell   # where he stood for the battle (overworld remembers it)
	if absi(spot.x - player.cell.x) + absi(spot.y - player.cell.y) != 1:
		spot = _beside(ow, player.cell)
		jun.place(spot)
	jun.face(TownMap.dir_name(player.cell - spot))
	player.face(TownMap.dir_name(spot - player.cell))
	await ow.call("cinema_bars", true)
	jun.show_emote("..." if result == "victory" else "music", 0.9)
	await tree.create_timer(0.6).timeout
	var lines: Array
	if result == "victory":
		lines = [
			"Jun: [surprised] ...Huh.",
			"Jun: [angry] Don't look so pleased. My shard's still waking up, that's all.",
		]
	else:
		lines = [
			"Jun: [laughing] Ha! Is that really all six Stones can do?",
			"Jun: [smug] Go patch your team up. I want a real fight next time.",
		]
	await dialog.say(lines)
	main.call("sfx", "charge")
	await ow.call("screen_flash", 0.4, 0.35)
	await dialog.say([
		"Jun: [pain] Ngh...!",
		"(The crystal on Jun's chest flares. Thin grey cracks of light crawl over his collarbone, then fade.)",
	])
	player.show_emote("?", 0.8)
	await tree.create_timer(0.5).timeout
	await dialog.say([
		"Jun: [worried] ...It's nothing. It does that.",
		"Jun: [determined] There are five more Wardens out there, %s. I'm getting to them first." % who,
	])
	# He heads for the north stairs and is gone: he fades out over his last two steps, still walking.
	var route: Array[Vector2i] = []
	for c in (ow.get("map") as TownMap).find_path(jun.cell, STAIRS):
		if c == jun.cell:
			continue
		if c == player.cell or route.size() >= 5:
			break
		route.append(c)
	var step_time := 16 * Actor.TICK
	for i in route.size():
		if i == maxi(0, route.size() - 2) and not quick:
			var tw := jun.create_tween()
			tw.tween_property(jun, "modulate:a", 0.0, step_time * float(route.size() - i))
		await jun.step(TownMap.dir_name(route[i] - jun.cell), 16)
	if route.is_empty() and not quick:
		var tw := jun.create_tween()
		tw.tween_property(jun, "modulate:a", 0.0, 0.35)
		await tw.finished
	jun.modulate.a = 0.0
	story_session.erase("rival_departing")
	ow.call("_place_npcs_for_flags")
	await tree.create_timer(0.2).timeout
	await ow.call("cinema_bars", false)
	ow.call("release_camera", 0.0)
	ow.call("_save")   # the map's arrival code (_on_enter) frees movement once every line is said


## A free tile next to `cell` for Jun to stand on (above you first, like he walked over).
static func _beside(ow: Control, cell: Vector2i) -> Vector2i:
	var map: TownMap = ow.get("map")
	for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN]:
		var c := cell + d
		if not map.is_blocked(c) and ow.call("_occupant", c) == null:
			return c
	return cell + Vector2i.UP
