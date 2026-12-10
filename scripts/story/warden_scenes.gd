class_name WardenScenes
extends RefCounted
## The Ink Warden in Sable Ink Cave (Chapter 1's first Warden, keeper of the Reality Stone).
##
## meet(): the first time you walk into its chamber, the cave goes quiet, the camera finds the black
## pool, the ink stands up into the Warden, a pale ring tightens around it and your gauntlet's dim
## Reality Stone shivers. Then "Enter the ring?" (YES starts the fight, NOT YET lets you prepare).
## after(): when you win, the Warden comes apart in ink flakes, a red light rises out of the pool and
## into your gauntlet (the Reality Stone wakes), and what's left of the ink settles, calm.
## main._finish_route_trial leaves story_session["after_scene"] = {"kind": "warden", "lines": [...]}.

const ACTOR := "sable_ink_warden"
const MAP := "sable_ink_cave"
const FLAG := "sable_ink_warden_defeated"
const CHAMBER := Rect2i(2, 5, 12, 8)          # x 2..13, rows 5..12: the pool room at the west end
const INK := Color("2a2350")
const RING := Color("e8e4ff")
const REALITY := Color("d23c3c")
const RISEN := Vector2(1.5, 1.5)        # a boss: half again as big as a person
const PUDDLE := Vector2(2.1, 0.3)       # flat in the pool
const CALM := Vector2(1.15, 1.15)       # beaten, head lowered


static func _story(main: Node) -> Dictionary:
	return (main.get("progress") as Dictionary).get("story", {})


static func should_meet(main: Node, ow: Control) -> bool:
	var map: TownMap = ow.get("map")
	var player: Actor = ow.get("player")
	if map == null or player == null or map.id != MAP or not (ow.get("npcs") as Dictionary).has(ACTOR):
		return false
	var story := _story(main)
	var session: Dictionary = ow.get("session")
	return not Story.has(story, FLAG) and not (story.get("party", []) as Array).is_empty() \
		and CHAMBER.has_point(player.cell) and not bool(session.get("warden_met", false)) \
		and not bool(session.get("warden_scene_running", false))


## How the Warden looks when the map is built: a flat ink puddle before you've met it this visit,
## small and dim once it's beaten ("the Warden lowers its head").
static func dress(main: Node, ow: Control) -> void:
	var map: TownMap = ow.get("map")
	var w: Actor = (ow.get("npcs") as Dictionary).get(ACTOR)
	if map == null or map.id != MAP or w == null or w.sprite == null:
		return
	var story := _story(main)
	var session: Dictionary = ow.get("session")
	if Story.has(story, FLAG) and not waiting(main):
		w.sprite.scale = CALM
		w.modulate = Color(0.7, 0.68, 0.85, 0.9)
	elif not Story.has(story, FLAG) and not bool(session.get("warden_met", false)):
		w.sprite.scale = PUDDLE     # still part of the pool
		w.modulate = Color(1, 1, 1, 0.75)
	elif not Story.has(story, FLAG):
		w.sprite.scale = RISEN


static func waiting(main: Node) -> bool:
	return str(((main.get("story_session") as Dictionary).get("after_scene", {}) as Dictionary).get("kind", "")) == "warden"


## The meeting. `talked` = you walked up and pressed Z on the puddle instead of stepping into the room.
static func meet(main: Node, ow: Control, talked := false) -> void:
	var session: Dictionary = ow.get("session")
	var w: Actor = (ow.get("npcs") as Dictionary).get(ACTOR)
	var player: Actor = ow.get("player")
	var dialog: DialogueBox = ow.get("dialog")
	if w == null or player == null or dialog == null or bool(session.get("warden_scene_running", false)):
		return
	if not talked and not should_meet(main, ow):
		return
	session["warden_scene_running"] = true
	session["warden_met"] = true
	ow.set("busy", true)
	ow.call("_suspend_movement")
	var story := _story(main)
	var who := str(story.get("name", Story.DEFAULT_NAME))
	var quick := bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	var tree := main.get_tree()
	# 1. The drip of the cave stops. Film bars; the camera drifts to the pool.
	main.call("ambience_hush")
	await ow.call("cinema_bars", true)
	await ow.call("pan_camera", w.position + Vector2(0, -20), 1.2)
	await tree.create_timer(0.2 if quick else 0.6).timeout
	await dialog.say(["(The dripping stops. The black pool at the end of the chamber is perfectly still.)"])
	# 2. The ink stands up.
	main.call("sfx", "charge")
	ow.set("cam_shake", 0.0 if quick else 2.5)
	var world: Node2D = ow.get("_world")
	if not quick:
		for i in 3:
			FieldPowers.melt_flakes(world, w.position + Vector2(-10 + 10 * i, 4), false)
		var rise := w.create_tween().set_parallel()
		rise.tween_property(w.sprite, "scale", RISEN, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		rise.tween_property(w, "modulate", Color.WHITE, 0.8)
		await rise.finished
	else:
		w.sprite.scale = RISEN
		w.modulate = Color.WHITE
	w.face(TownMap.dir_name(_rough(player.cell - w.cell)))
	w.show_emote("!", 0.7, 30.0)
	main.call("sfx", "alert")
	# 3. The pale ring tightens around it.
	var ring := _ring(w, quick)
	await tree.create_timer(0.3 if quick else 0.9).timeout
	# 4. Your gauntlet answers.
	var glint := _glint(player, quick)
	await dialog.say([
		"(Ink climbs out of the pool and holds a shape. Two yellow eyes open.)",
		"(A pale ring tightens around it: the same ring that's cut into the cave wall.)",
		"%s: ...It's looking at my gauntlet." % who,
		"(The red Stone on your wrist shivers, dim, as if something is holding it down.)",
		"(Guard when that ring flashes in battle. You can still turn back.)",
	])
	if is_instance_valid(glint):
		glint.queue_free()
	var choice := await dialog.choose(["YES", "NOT YET"], 1, "Enter the ring?", "Ink Warden")
	session["warden_scene_running"] = false
	if choice == 0 and str(ow.call("_save")) == "":
		if is_instance_valid(ring):
			ring.queue_free()
		await ow.call("begin_route_trial", w)
		return
	# NOT YET: the ring loosens and the Warden sways, waiting.
	if is_instance_valid(ring):
		var tw := ring.create_tween()
		tw.tween_property(ring, "modulate:a", 0.0, 0.4)
		tw.tween_callback(ring.queue_free)
	w.show_emote("...", 0.8, 30.0)
	await dialog.say(["(The ink sways, waiting. It doesn't follow you.)"])
	main.set("ambience_hushed", false)
	await ow.call("cinema_bars", false)
	await ow.call("release_camera", 0.5)
	ow.set("busy", false)


## The win: the Warden comes apart, the Reality Stone wakes.
static func after(main: Node, ow: Control) -> void:
	var story_session: Dictionary = main.get("story_session")
	var info: Dictionary = story_session.get("after_scene", {})
	story_session.erase("after_scene")
	var w: Actor = (ow.get("npcs") as Dictionary).get(ACTOR)
	var player: Actor = ow.get("player")
	var dialog: DialogueBox = ow.get("dialog")
	var lines: Array = info.get("lines", [])
	if w == null or player == null or dialog == null:
		if dialog != null and not lines.is_empty():
			await dialog.say(lines)
		return
	ow.set("busy", true)
	var quick := bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	var tree := main.get_tree()
	var world: Node2D = ow.get("_world")
	main.call("ambience_hush")
	await ow.call("cinema_bars", true)
	await ow.call("pan_camera", (w.position + player.position) / 2.0 + Vector2(0, -20), 0.8)
	# 1. It shudders and the ring around it snaps.
	await dialog.say(["(The Ink Warden shudders. Its pale ring cracks.)"])
	main.call("sfx", "hit_weak")
	if not quick:
		var x0 := w.position.x
		var shake := w.create_tween()
		for i in 6:
			shake.tween_property(w, "position:x", x0 + (3.0 if i % 2 == 0 else -3.0), 0.05)
		shake.tween_property(w, "position:x", x0, 0.05)
		await shake.finished
	var ring := _ring(w, true)
	ring.modulate.a = 0.9
	var snap := ring.create_tween().set_parallel()
	snap.tween_property(ring, "scale", Vector2(2.4, 2.4), 0.45 if not quick else 0.01)
	snap.tween_property(ring, "modulate:a", 0.0, 0.45 if not quick else 0.01)
	snap.chain().tween_callback(ring.queue_free)
	# 2. It comes apart into ink flakes and sinks back into the pool.
	for i in 4:
		FieldPowers.melt_flakes(world, w.position + Vector2(-12 + 8 * i, -6 * (i % 2)), quick)
	var sink := w.create_tween().set_parallel()
	sink.tween_property(w.sprite, "scale", PUDDLE, 0.9 if not quick else 0.01).set_trans(Tween.TRANS_SINE)
	sink.tween_property(w, "modulate:a", 0.55, 0.9 if not quick else 0.01)
	await sink.finished
	# 3. A red light rises out of the pool and flies into your gauntlet.
	if str(info.get("stone", "")) != "":
		await stone_light(main, ow, w.position + Vector2(0, -10), player, quick)
		main.call("sfx", "charge")
		await ow.call("screen_flash", 0.7, 0.5)
		var glint := _glint(player, quick)
		await dialog.say(lines)
		if is_instance_valid(glint):
			glint.queue_free()
	elif not lines.is_empty():
		await dialog.say(lines)
	# 4. What's left settles, calm.
	var calm := w.create_tween().set_parallel()
	calm.tween_property(w.sprite, "scale", CALM, 0.8 if not quick else 0.01).set_trans(Tween.TRANS_SINE)
	calm.tween_property(w, "modulate", Color(0.7, 0.68, 0.85, 0.9), 0.8 if not quick else 0.01)
	await calm.finished
	await dialog.say(["(The ink settles back into the pool. The Warden lowers its head and stays there, quiet.)"])
	main.set("ambience_hushed", false)
	await ow.call("cinema_bars", false)
	await ow.call("release_camera", 0.5)
	ow.call("_save")   # the map's arrival code (_on_enter) frees movement once every line is said


## A pale ellipse on the ground around the Warden that tightens in (or appears at once).
static func _ring(w: Actor, quick: bool) -> Line2D:
	var ring := Line2D.new()
	var pts := PackedVector2Array()
	for i in 33:
		var t := TAU * i / 32.0
		pts.append(Vector2(cos(t) * 38.0, sin(t) * 15.0))
	ring.points = pts
	ring.width = 2.0
	ring.default_color = RING
	ring.position = Vector2(0, -2)
	ring.show_behind_parent = true
	w.add_child(ring)
	if quick:
		return ring
	ring.scale = Vector2(2.2, 2.2)
	ring.modulate.a = 0.0
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.9, 0.4)
	tw.chain().tween_callback(func():
		if is_instance_valid(ring):
			var pulse := ring.create_tween().set_loops()
			pulse.tween_property(ring, "modulate:a", 0.45, 0.5)
			pulse.tween_property(ring, "modulate:a", 0.9, 0.5))
	return ring


## A small red spark pulsing at your wrist (the Reality Stone).
static func _glint(player: Actor, quick: bool) -> Node2D:
	var g := Polygon2D.new()
	g.polygon = PackedVector2Array([Vector2(0, -4), Vector2(3, 0), Vector2(0, 4), Vector2(-3, 0)])
	g.color = REALITY
	g.position = Vector2(9, -18)
	g.z_index = 3
	player.add_child(g)
	if not quick:
		var tw := g.create_tween().set_loops()
		tw.tween_property(g, "scale", Vector2(1.6, 1.6), 0.25)
		tw.tween_property(g, "scale", Vector2(0.8, 0.8), 0.25)
	return g


## A light (red: the Reality Stone) floats up from `from` and arcs into the player's gauntlet.
static func stone_light(main: Node, ow: Control, from: Vector2, player: Actor, quick: bool, tint := REALITY) -> void:
	if quick:
		return
	var world: Node2D = ow.get("_world")
	var g := Gradient.new()
	g.set_color(0, tint.lightened(0.55))
	g.set_color(1, Color(tint, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 72
	tex.height = 72
	var orb := Sprite2D.new()
	orb.texture = tex
	orb.position = from
	orb.z_index = 8
	orb.scale = Vector2(0.3, 0.3)
	world.add_child(orb)
	var up := orb.create_tween().set_parallel()
	up.tween_property(orb, "position", from + Vector2(0, -56), 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	up.tween_property(orb, "scale", Vector2(1.2, 1.2), 1.0)
	await up.finished
	# it hangs there a moment, pulsing, before it goes to you
	var pulse := orb.create_tween()
	pulse.tween_property(orb, "scale", Vector2(1.5, 1.5), 0.25)
	pulse.tween_property(orb, "scale", Vector2(1.1, 1.1), 0.25)
	await pulse.finished
	ow.call("pan_camera", player.position + Vector2(0, -20), 0.7)
	var target := player.position + Vector2(9, -18)
	var fly := orb.create_tween().set_parallel()
	fly.tween_property(orb, "position", target, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fly.tween_property(orb, "scale", Vector2(0.4, 0.4), 0.7)
	await fly.finished
	orb.queue_free()


static func _rough(d: Vector2i) -> Vector2i:
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0) if d.x != 0 else Vector2i.DOWN
	return Vector2i(0, signi(d.y))
