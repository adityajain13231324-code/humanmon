class_name ClockspireScenes
extends RefCounted
## Chapter 3's cutscenes and town moments (the North Rail, Clockspire, the Stopped Tower). See docs/CHAPTER3.md.
##
## on_enter() runs from the map's arrival code, once the arrival lines are said:
##   north_rail   first visit: the camera runs up the line past the broken spans to the far clock tower.
##   clockspire   first visit: the silence, the pigeons hanging in the air, Verity stuck mid-sentence.
##                with Tamsin's key: the colour drains out of the plaza and Dio Brando is suddenly at the door.
##                after the Clock Warden: the town wakes (bells, the fountain, the pigeons), and Jun walks in.
##                after that: now and then a small random moment in the plaza.
##   clockspire_clockshop  without the tower key: Tamsin calls you over and hands it to you.
##   stopped_tower first visit: the hall's dead pendulum, and the hint about STEP.
## after() is the Clock Warden's after-battle scene: the face cracks, a green light flies into your gauntlet.
## sign_lines() gives the plaza's clocks, fountain and pigeons lines that change with the story.

const TIME := Color("3fae5a")
const WARDEN := "tower_clock_warden"
const ECHOES := "tower_echoes"
const WARDEN_SCENE := "clock_warden"
const WARDEN_CELL := Vector2i(7, 6)
## Where you stand for the Warden's last moments: right below it, so the camera (the Clock Room is a screen tall) shows
## you above the talk box instead of half under it (owner's screenshot, 2026-12-21).
const FACE_OFF := Vector2i(7, 8)


static func _story(main: Node) -> Dictionary:
	return (main.get("progress") as Dictionary).get("story", {})


static func _quick(main: Node) -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


static func _wait(main: Node, seconds: float) -> void:
	await main.get_tree().create_timer(0.05 if _quick(main) else seconds).timeout


static func _npc(ow: Control, id: String) -> Actor:
	return (ow.get("npcs") as Dictionary).get(id)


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
		"north_rail":
			if Story.has(story, "north_rail_open") and not Story.has(story, "rail_arrival_seen"):
				await rail_arrival(main, ow)
				return true
		"clockspire":
			if Story.has(story, "clock_warden_defeated") and not Story.has(story, "cs_wake_seen"):
				await town_wakes(main, ow)
				return true
			if Story.has(story, "tower_key") and not Story.has(story, "dio_trusted") and not Story.has(story, "cs_dio_intro"):
				await dio_intro(main, ow)
				return true
			if not Story.has(story, "cs_arrival_seen"):
				await arrival(main, ow)
				return true
			return await random_moment(main, ow)
		"clockspire_clockshop":
			if not Story.has(story, "tower_key"):
				await tamsin_calls(main, ow)
				return true
		"clockspire_old_quarter":
			hide_kids(main, ow)
			if not Story.has(story, "oq_arrival_seen"):
				await old_quarter_arrival(main, ow)
				return true
		"stopped_tower":
			if not Story.has(story, "tower_hall_seen"):
				await tower_hall(main, ow)
				return true
	return false


## Walking into the clock shop without the tower key: Tamsin spots you and talks to you at once, so the key
## (her normal talk entry, which sets tower_key) can't be missed (owner, 2026-12-20: "make it easier").
static func tamsin_calls(main: Node, ow: Control) -> void:
	var tamsin := _npc(ow, "cs_tamsin")
	if tamsin == null:
		return
	tamsin.show_emote("!", 0.8, 30.0)
	main.call("sfx", "alert")
	await _wait(main, 0.5)
	await ow.call("_talk", tamsin)


# ------------------------------------------------------------------ the North Rail

static func rail_arrival(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "rail_arrival_seen")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var who := str(story.get("name", Story.DEFAULT_NAME))
	await _begin(main, ow)
	await ow.call("pan_camera", Actor.feet(Vector2i(18, 27)) + Vector2(0, -20), 1.2)
	await dialog.say(["(Fresh planks, chewed to splinters. Something has been eating the creek span.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(18, 12)) + Vector2(0, -20), 1.4)
	await dialog.say(["(Further up, the rail just stops. Two bent tracks hang over a gorge full of fog.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(18, 2)) + Vector2(0, -20), 1.4)
	main.call("sfx", "clock_chime")
	await _wait(main, 0.6)
	await dialog.say([
		"(Far above the cutting, a clock tower stands on the ridge. You can just read its face: 4:17.)",
		"%s: ...It's a quarter past four. It's been a quarter past four since I was in Kogane." % who,
	])
	await ow.call("pan_camera", player.position + Vector2(0, -16), 1.0)
	var bram := _npc(ow, "rail_bram")
	if bram != null:
		bram.face(TownMap.dir_name(_toward(player.cell - bram.cell)))
		bram.show_emote("!", 0.8, 30.0)
		main.call("sfx", "alert")
		await dialog.say(["Bram: Oi! You there! You're not crew, are you? Come over to the fire, I could use a hand."], "Foreman Bram")
	await _end(main, ow)


# ------------------------------------------------------------------ Clockspire

static func arrival(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "cs_arrival_seen")
	Story.note_visit(story, "clockspire")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var who := str(story.get("name", Story.DEFAULT_NAME))
	await _begin(main, ow)
	await _wait(main, 0.5)
	await dialog.say(["(No wind. No footsteps. Not one clock ticking, in a town full of clocks.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(21, 18)) + Vector2(0, -40), 1.6)
	await dialog.say(["(The fountain's spray hangs in the air like glass. Pigeons hang above it, wings out, going nowhere.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(21, 8)) + Vector2(0, -30), 1.4)
	await dialog.say(["(The great clock on the tower says 4:17. The minute hand shivers... and stays.)"])
	var verity := _npc(ow, "cs_verity")
	if verity != null:
		await ow.call("pan_camera", verity.position + Vector2(0, -20), 1.0)
		await dialog.say(["Do you think it'll...", "(She looks up at the sky, then back down, then up again, like a song stuck on one note.)"], "Verity")
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.9)
	player.show_emote("?", 0.8, 30.0)
	await dialog.say([
		"%s: Everyone's moving. But nothing's... going anywhere." % who,
		"(Your gauntlet feels cold. The dim green Stone on it, the one you've never seen glow, gives a single faint tick.)",
		"(Pell said his friend Tamsin keeps the clocks here. The mayor might know where to find her.)",
	])
	await _end(main, ow)


static func dio_intro(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "cs_dio_intro")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var dio := _npc(ow, "cs_dio")
	var world: Node2D = ow.get("_world")
	var quick := _quick(main)
	var who := str(story.get("name", Story.DEFAULT_NAME))
	await _begin(main, ow)
	if dio != null:
		dio.modulate.a = 0.0
	await ow.call("pan_camera", Actor.feet(Vector2i(21, 12)) + Vector2(0, -24), 1.2)
	await dialog.say(["(You hold up Tamsin's key. The tower door is right there.)"])
	# The colour drains out of the plaza for one heartbeat: someone else just stopped time.
	main.call("sfx", "charge")
	if world != null and not quick:
		var grey := world.create_tween()
		grey.tween_property(world, "modulate", Color(0.45, 0.42, 0.6), 0.35)
		await grey.finished
	ow.set("cam_shake", 0.0 if quick else 3.0)
	await ow.call("screen_flash", 0.6, 0.35)
	if dio != null:
		dio.modulate.a = 1.0
		dio.face("down")
	if world != null:
		var back := world.create_tween()
		back.tween_property(world, "modulate", Color.WHITE, 0.01 if quick else 0.6)
		await back.finished
	await dialog.say([
		"(Between one blink and the next, a man in gold is standing in front of the door. He was not there before.)",
	])
	await dialog.say([
		"Did you feel that? That was MY trick. A real one. Not this sad, stuck little minute.",
		"Something in that tower has been copying me for a year, and the whole town is too dull to notice.",
	], "Dio Brando")
	player.show_emote("!", 0.7, 30.0)
	await dialog.say(["%s: You're... standing in my way." % who])
	await dialog.say(["Everyone is in somebody's way. Come and show me why you shouldn't be in mine."], "Dio Brando")
	await _end(main, ow)


static func town_wakes(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "cs_wake_seen")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var who := str(story.get("name", Story.DEFAULT_NAME))
	await _begin(main, ow)
	await ow.call("pan_camera", Actor.feet(Vector2i(21, 8)) + Vector2(0, -30), 1.2)
	main.call("sfx", "clock_chime")
	await _wait(main, 0.5)
	await dialog.say(["(DONG. The tower bell rings once. The great clock's hands lurch... and keep going.)"])
	main.call("sfx", "clock_chime")
	await ow.call("pan_camera", Actor.feet(Vector2i(21, 18)) + Vector2(0, -36), 1.2)
	await dialog.say(["(The fountain's glass spray falls with a splash. The pigeons drop out of the air, flap, and land.)"])
	for id in ["cs_pippa", "cs_verity", "cs_lark", "cs_gus", "cs_ferris"]:
		var a := _npc(ow, id)
		if a != null:
			a.show_emote("!", 0.9, 30.0)
	main.call("sfx", "alert")
	await dialog.say(["...it'll RAIN? Oh! I said it! I finished it!"], "Verity")
	await dialog.say(["The pigeons LANDED! Did everyone see? They landed!"], "Pippa")
	await dialog.say(["My letters! Oh no, a whole year of letters!"], "Postman Lark")
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.9)
	var jun := _npc(ow, "cs_jun")
	if jun != null:
		var start := Vector2i(21, 34)
		jun.place(start)
		jun.face("up")
		await _wait(main, 0.3)
		await dialog.say(["HEY! %s!" % who], "Jun")
		await ow.call("walk_up_to_player", jun)
		await dialog.say([
			"I heard the bells from halfway up the rail. The whole ridge heard them.",
			"[smug] Took the long way round. You're not the only one who's been busy.",
			"Rematch. Right here, by the fountain. Don't make me wait a year.",
		], "Jun")
	await dialog.say(["(Clockspire is moving again. Everyone in town will want a word with you.)"])
	await _end(main, ow)


## A small surprise in the plaza after the town wakes, about one visit in three. Returns true when one played.
static func random_moment(main: Node, ow: Control) -> bool:
	var story := _story(main)
	if not Story.has(story, "clock_warden_defeated"):
		return false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if rng.randf() > 0.35:
		return false
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var moment := rng.randi_range(0, 4)
	ow.set("busy", true)
	match moment:
		0:
			player.show_emote("!", 0.8, 30.0)
			await dialog.say(["(A pigeon lands on your head. It looks very pleased with itself. Then it leaves.)"])
		1:
			var pippa := _npc(ow, "cs_pippa")
			if pippa != null:
				pippa.show_emote("♪", 0.9, 30.0)
			await dialog.say(["(Pippa sprints past with her arms out, chasing pigeons. The pigeons are winning.)"])
		2:
			main.call("sfx", "clock_chime")
			await dialog.say(["(The tower strikes the quarter hour. Every clock in Tamsin's shop answers it a second later.)"])
		3:
			var gus := _npc(ow, "cs_gus")
			if gus != null:
				gus.show_emote("...", 1.0, 30.0)
			await dialog.say(["(An orange rolls off Gus's cart and across the plaza. It stops right at your feet.)"], "")
			var bag: Dictionary = story.get_or_add("bag", {})
			bag["small_potion"] = mini(int(bag.get("small_potion", 0)) + 1, 99)
			main.call("item_toast", "small_potion", 1)
			await dialog.say(["Gus: Keep it. Well, not the orange. Here, have a Small Potion instead. Long story."])
		_:
			var lark := _npc(ow, "cs_lark")
			if lark != null:
				lark.show_emote("!", 0.8, 30.0)
			await dialog.say(["(Postman Lark jogs by with a sack of letters taller than he is.)", "Lark: Three hundred and four to go!"])
	ow.set("busy", false)
	return true


# ------------------------------------------------------------------ the Old Quarter

## Hide-and-seek: the three Lane kids hide in different dead ends of the Hedge Maze every visit (the map's
## "hide_spots"), until you've found all three and Kip has given the prize.
static func hide_kids(main: Node, ow: Control) -> void:
	var story := _story(main)
	if Story.has(story, "oq_hs_won"):
		return
	var map: TownMap = ow.get("map")
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % map.id))
	if not raw is Dictionary:
		return
	var spots: Array = (raw as Dictionary).get("hide_spots", [])
	if spots.size() < 3:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var order := spots.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = order[i]
		order[i] = order[j]
		order[j] = tmp
	var player: Actor = ow.get("player")
	var k := 0
	for n in 3:
		var kid := _npc(ow, "oq_hide_%d" % (n + 1))
		if kid == null:
			continue
		while k < order.size() and Vector2i(int(order[k][0]), int(order[k][1])) == player.cell:
			k += 1
		if k >= order.size():
			return
		var c := Vector2i(int(order[k][0]), int(order[k][1]))
		k += 1
		kid.place(c)
		kid.home = c


static func old_quarter_arrival(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "oq_arrival_seen")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	await _begin(main, ow)
	await ow.call("pan_camera", Actor.feet(Vector2i(19, 12)) + Vector2(0, -20), 1.1)
	await dialog.say(["(Narrow lanes, tall leaning houses, and a canal whose water stands as still as a mirror.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(9, 9)) + Vector2(0, -20), 1.3)
	await dialog.say(["(Across the bridge, a hedge maze. Somewhere inside it, a child giggles. Then stops. Then giggles again, the exact same giggle.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(9, 24)) + Vector2(0, -20), 1.1)
	await dialog.say(["(Past the fallen bridge, an old man in a yard full of gears looks up and waves at you.)"])
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.8)
	await _end(main, ow)


# ------------------------------------------------------------------ the Stopped Tower

static func tower_hall(main: Node, ow: Control) -> void:
	var story := _story(main)
	Story.set_flag(story, "tower_hall_seen")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	await _begin(main, ow)
	await ow.call("pan_camera", Actor.feet(Vector2i(9, 7)) + Vector2(0, -20), 1.1)
	await dialog.say(["(The great pendulum hangs at the end of its swing, tilted, as if someone pressed pause mid-tock.)"])
	await ow.call("pan_camera", Actor.feet(Vector2i(10, 10)) + Vector2(0, -10), 0.9)
	await dialog.say(["(Below it, the floor drops into a pit of giant still gears. The stairs are on the far side.)"])
	if FieldPowers.can_step(story):
		await dialog.say(["(Your Space Stone hums. You could STEP across.)"])
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.8)
	await _end(main, ow)


# ------------------------------------------------------------------ the Clock Warden falls

static func waiting(main: Node) -> bool:
	return str(((main.get("story_session") as Dictionary).get("after_scene", {}) as Dictionary).get("kind", "")) == WARDEN_SCENE


static func after(main: Node, ow: Control) -> void:
	var story_session: Dictionary = main.get("story_session")
	var info: Dictionary = story_session.get("after_scene", {})
	story_session.erase("after_scene")
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var text: StoryText = ow.get("text")
	var said: Array = []
	if text != null:
		said = ((text.section("npcs").get(WARDEN, {}) as Dictionary).get("after_battle", []) as Array).duplicate()
	var lines: Array = info.get("lines", [])
	if dialog == null or player == null:
		return
	var quick := _quick(main)
	var warden := _npc(ow, WARDEN)
	var echoes := _npc(ow, ECHOES)
	if echoes != null:
		echoes.hide()   # the Echoes rise out of the ink only once the Warden is gone
	var at := warden.position if warden != null else Actor.feet(WARDEN_CELL)
	await _begin(main, ow)
	# Step up in front of the Warden so you are on screen with it, above the talk box.
	var map: TownMap = ow.get("map")
	if map != null and player.cell.y > FACE_OFF.y:
		await _walk_player(main, player, map.find_path(player.cell, FACE_OFF), quick)
	player.face("up")
	await ow.call("pan_camera", (at + player.position) / 2.0 + Vector2(0, -20), 0.8)
	main.call("sfx", "hit_weak")
	ow.set("cam_shake", 0.0 if quick else 3.0)
	if warden != null and not quick:
		var x0 := warden.position.x
		var shake := warden.create_tween()
		for i in 6:
			shake.tween_property(warden, "position:x", x0 + (3.0 if i % 2 == 0 else -3.0), 0.05)
		shake.tween_property(warden, "position:x", x0, 0.05)
	await dialog.say(said)
	# The broken Warden fades out in a green shimmer, and its light flies into your gauntlet.
	if warden != null:
		if not quick:
			var fade := warden.create_tween().set_parallel()
			fade.tween_property(warden, "modulate", Color(0.7, 1.8, 0.9, 0.0), 0.7)
			fade.tween_property(warden, "scale", Vector2(1.25, 0.6), 0.7).set_trans(Tween.TRANS_SINE)
			await fade.finished
		warden.hide()
	await WardenScenes.stone_light(main, ow, at + Vector2(0, -16), player, quick, TIME)
	main.call("sfx", "charge")
	await ow.call("screen_flash", 0.7, 0.5)
	await dialog.say(lines)
	await dialog.say([
		"(The back of the great clock face glows. Through the glass numbers you can see the plaza far below...)",
		"(...and the fountain, moving.)",
	])
	if echoes != null and is_instance_valid(echoes):
		# What's left of the ink pools where the Warden fell (the optional Warden Echoes, talk to it any time).
		echoes.modulate.a = 0.0
		echoes.show()
		var pool := echoes.create_tween()
		pool.tween_property(echoes, "modulate:a", 1.0, 0.05 if quick else 0.8)
	await _end(main, ow)
	ow.call("_place_npcs_for_flags")


# ------------------------------------------------------------------ things in the plaza

## Lines for the plaza's clocks, fountain and pigeons, which change once the town wakes. "" = use the usual sign.
static func sign_lines(id: String, main: Node, ow: Control) -> Array:
	var story := _story(main)
	var awake := Story.has(story, "clock_warden_defeated")
	match id:
		"cs_street_clock":
			if not awake:
				return ["A tall street clock. 4:17.", "(You tap the glass. The minute hand trembles, as if it wants to move but has forgotten how.)"]
			var now := WorldTime.now(story, main.get("settings"))
			return ["A tall street clock. It says %s, and it's right." % WorldTime.clock_text(now),
				"(Somewhere a little girl is cheering at every tick.)"]
		"cs_fountain":
			if not awake:
				return ["The fountain's water hangs in the air like glass.", "(You touch a frozen droplet. It's cool, and it doesn't move at all.)"]
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			var roll := rng.randi_range(0, 3)
			if roll == 0 and not Story.has(story, "cs_fountain_coin"):
				Story.set_flag(story, "cs_fountain_coin")
				Story.add_money(story, 50)
				return ["The fountain is running again, splashing and sparkling.", "(At the bottom, a coin glints. Someone made a wish a year ago and it's finally landed. You found 50 G!)"]
			return [["The fountain splashes happily. A pigeon is taking a bath in it.", "(It glares at you. This is ITS fountain now.)"],
				["You make a wish and drop in a pebble. Plip.", "(Nothing happens. But the water does sparkle a little more. Probably.)"],
				["The fountain is running again. Pippa says it's the best fountain in the world. She has seen one fountain."]][rng.randi_range(0, 2)]
		"cs_pigeons":
			if not awake:
				return ["A pigeon hangs in mid-air, wings spread, one beady eye fixed on a breadcrumb it will never reach."]
			return ["The pigeons coo and waddle about. One of them is definitely following you."]
	return []


## Walks the player along `path` in a scene (a tween per tile with the walking frames; the field's own walking is
## off while a scene runs). The save keeps the new spot.
static func _walk_player(main: Node, player: Actor, path: Array, quick: bool) -> void:
	for c: Vector2i in path:
		if c == player.cell:
			continue
		var dir := TownMap.dir_name(c - player.cell)
		player.face(dir)
		if not quick:
			var row := int(Actor.ROWS.get(dir, 0))
			player.sprite.frame = row * 3 + 1 + (player.cell.x + player.cell.y) % 2
			var tw := player.create_tween()
			tw.tween_property(player, "position", Actor.feet(c), 16 * Actor.TICK)
			await tw.finished
		player.place(c)
		player.face(dir)
	var story := _story(main)
	story["pos"] = [player.cell.x, player.cell.y]
	story["facing"] = player.facing


static func _toward(d: Vector2i) -> Vector2i:
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0)
	return Vector2i(0, signi(d.y))
