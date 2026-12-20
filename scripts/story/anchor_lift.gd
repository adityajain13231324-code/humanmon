class_name AnchorLift
extends RefCounted
## Chapter 2: Kratos lifts the ropeway cable back onto its sheave at the Anchor Winch (the far end of the Windline
## Cable Trail). Plays from the winch's talk entry with "event": "anchor_lift" (data/story/
## route1_destinations_dialogue.json, the entry's "lines" and "scene" texts), once the brake is set and Kratos has
## joined. He doesn't have to be in your party: a light leaves your gauntlet and he steps out of it.
##
## The scene: the camera goes to the cage, Kratos walks under the hanging cable, grips it over his head ("Stand
## back."), crouches and strains while the cage groans, then heaves: the cable flies up over the wheel and drops into
## it with a BOOM (shake, flash, dust). Dagny pins the winch, Kratos nods and goes back into the gauntlet, and a last
## line says where to go next (Tetsu at the station). The scene is skippable once seen, like every film-bar scene.
## Pictures (Kratos's lift frames, the slack and seated cable): tools/make_anchor_lift.py.

const SPOT := Vector2i(37, 12)       # under the hanging cable, at the cage's front right
const ARRIVE := Vector2i(37, 13)     # where he steps out of the light (the trail, just below SPOT)
const DAGNY := "cable_dagny"
const WINCH := "cable_winch"
const LIFT_SHEET := "res://assets/overworld/people/kratos_lift.png"
const WALK_SHEET := "res://assets/overworld/people/kratos.png"
const SLACK_OVERLAY := "anchor_cable_slack"

# The cable in map pixels, from the top of the sheave to its loose end (same points as tools/make_anchor_lift.py).
const SLACK := [Vector2(1136, 198), Vector2(1150, 201), Vector2(1160, 212), Vector2(1169, 229), Vector2(1177, 251),
	Vector2(1185, 276), Vector2(1191, 302), Vector2(1195, 324), Vector2(1198, 344), Vector2(1199, 360)]
const GRIP := [Vector2(1136, 198), Vector2(1150, 201), Vector2(1160, 212), Vector2(1169, 229), Vector2(1177, 251),
	Vector2(1185, 276), Vector2(1191, 302), Vector2(1196, 326), Vector2(1199, 348), Vector2(1200, 369)]
const TAUT := [Vector2(1136, 198), Vector2(1150, 201), Vector2(1160, 212), Vector2(1166, 235), Vector2(1171, 257),
	Vector2(1177, 280), Vector2(1183, 303), Vector2(1189, 326), Vector2(1194, 348), Vector2(1200, 371)]
const WHIP := [Vector2(1136, 198), Vector2(1150, 201), Vector2(1162, 208), Vector2(1174, 204), Vector2(1182, 190),
	Vector2(1182, 174), Vector2(1172, 162), Vector2(1158, 160), Vector2(1148, 168), Vector2(1150, 182)]
const SEATED := [Vector2(1136, 198), Vector2(1145, 200), Vector2(1153, 205), Vector2(1158, 213), Vector2(1160, 222),
	Vector2(1160, 237), Vector2(1160, 252), Vector2(1160, 267), Vector2(1160, 282), Vector2(1160, 296)]


## The cable while it moves: drawn like the painted one (dark edge, iron, a thin highlight), over the cage.
class Cable extends Node2D:
	var pts: Array = []
	var dust: Array = []   # [position, age] puffs from the BOOM

	func set_shape(p: Array) -> void:
		pts = p
		queue_redraw()

	func _process(delta: float) -> void:
		if dust.is_empty():
			return
		for d: Array in dust:
			d[1] = float(d[1]) + delta
		dust = dust.filter(func(d: Array) -> bool: return float(d[1]) < 0.9)
		queue_redraw()

	func _draw() -> void:
		if pts.size() >= 2:
			var line := AnchorLift.smooth(pts)
			draw_polyline(line, Color8(42, 34, 48), 5.0)
			draw_polyline(line, Color8(80, 88, 100), 3.0)
			var hi := PackedVector2Array()
			for p: Vector2 in line:
				hi.append(p + Vector2(-1, 0))
			draw_polyline(hi, Color8(118, 128, 142), 1.0)
		for d: Array in dust:
			var k := float(d[1]) / 0.9
			var at: Vector2 = d[0]
			draw_circle(at + Vector2(0, -k * 10.0), 3.0 + k * 7.0, Color(0.86, 0.8, 0.68, 0.7 * (1.0 - k)))


## A Catmull-Rom curve through the points (4 samples a span), so the cable bends instead of kinking.
## Same as smooth() in tools/make_anchor_lift.py.
static func smooth(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var last := pts.size() - 1
	for i in last:
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, last)]
		for k in 4:
			var t := k / 4.0
			out.append(0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
				+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	out.append(pts[last])
	return out


static func _story(main: Node) -> Dictionary:
	return (main.get("progress") as Dictionary).get("story", {})


static func _quick(main: Node) -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


static func _wait(main: Node, seconds: float) -> void:
	await main.get_tree().create_timer(0.05 if _quick(main) else seconds).timeout


static func _lines(ow: Control, scene: Dictionary, key: String) -> Array:
	return StoryText.fill_all(scene.get(key, []), ow.call("_vars"))


## The cable's shape moving from `from` to `to` over `seconds`. Returns the tween to wait on, or null when it was
## instant (Reduced Motion).
static func _morph(main: Node, cable: Cable, from: Array, to: Array, seconds: float, trans := Tween.TRANS_SINE,
		easing := Tween.EASE_IN_OUT) -> Tween:
	if _quick(main) or seconds <= 0.0:
		cable.set_shape(to)
		return null
	var step := func(t: float) -> void:
		var out: Array = []
		for i in to.size():
			out.append((from[i] as Vector2).lerp(to[i], t))
		cable.set_shape(out)
	var tw := cable.create_tween()
	tw.tween_method(step, 0.0, 1.0, seconds).set_trans(trans).set_ease(easing)
	return tw


static func _finish(tw: Tween) -> void:
	if tw != null and tw.is_valid() and tw.is_running():
		await tw.finished


## Kratos's map person, or his lift pose (frame 0 grip, 1 strain, 2 heave: kratos_lift.png, three 32 x 56 frames).
static func _pose(k: Actor, frame: int) -> void:
	if frame < 0:
		k.sprite.texture = load(WALK_SHEET)
		k.sprite.hframes = 3
		k.sprite.vframes = 4
		k.sprite.offset = Vector2(0, -22)
		k.face("down")
		return
	if k.sprite.texture.resource_path != LIFT_SHEET:
		k.sprite.texture = load(LIFT_SHEET)
		k.sprite.hframes = 3
		k.sprite.vframes = 1
		k.sprite.offset = Vector2(0, -26)
	k.sprite.frame = frame


static func play(main: Node, ow: Control, entry: Dictionary) -> void:
	var story := _story(main)
	var dialog: DialogueBox = ow.get("dialog")
	var player: Actor = ow.get("player")
	var world: Node2D = ow.get("_world")
	var npcs: Dictionary = ow.get("npcs")
	var scene: Dictionary = entry.get("scene", {})
	var quick := _quick(main)
	var def: CharacterDef = (main.get("content") as ContentDB).get_character("kratos")
	var tint: Color = Stones.COLORS.get(def.stone if def != null else "", GauntletUI.GOLD)
	var session: Dictionary = ow.get("session")
	var partner: Node = ow.get("partner")
	if partner != null and str(partner.call("lead_id")) == "kratos":
		session["partner_in_scene"] = true   # he's walking behind you: he steps out of the light instead
	ow.set("busy", true)
	ow.call("_suspend_movement")
	main.call("ambience_hush")
	await ow.call("cinema_bars", true)
	await ow.call("pan_camera", Vector2(1168, 320), 0.9)
	await dialog.say(StoryText.fill_all(entry.get("lines", []), ow.call("_vars")))

	# The painted slack cable makes way for one that can move.
	var slack: Sprite2D = null
	for pair: Array in ow.get("_overlays"):
		var tex := (pair[0] as Sprite2D).texture
		if tex != null and tex.resource_path.contains(SLACK_OVERLAY):
			slack = pair[0]
	var cable := Cable.new()
	cable.z_index = 5
	world.add_child(cable)
	cable.set_shape(SLACK)
	if slack != null:
		slack.visible = false

	# A light leaves your gauntlet and Kratos steps out of it.
	await ow.call("pan_camera", (player.position + Actor.feet(SPOT)) / 2.0 + Vector2(0, -24), 0.6)
	main.call("sfx", "charge")
	var k: Actor = ow.call("_make_actor", "anchor_kratos", "person", load(WALK_SHEET), ARRIVE, "up")
	k.modulate = Color(tint.r * 2.0, tint.g * 2.0, tint.b * 2.0, 0.0)
	if not quick:
		var orb := _orb(world, tint)
		orb.position = player.position + Vector2(9, -18)
		var fly := orb.create_tween().set_parallel()
		fly.tween_property(orb, "position", k.position + Vector2(0, -20), 0.55).set_trans(Tween.TRANS_SINE)
		fly.tween_property(orb, "scale", Vector2(1.3, 1.3), 0.55)
		await fly.finished
		orb.queue_free()
	main.call("sfx", "stone_socket")
	ow.call("screen_flash", 0.35, 0.3)
	var appear := k.create_tween()
	appear.tween_property(k, "modulate", Color.WHITE, 0.01 if quick else 0.45)
	await appear.finished
	await dialog.say(_lines(ow, scene, "appear"))
	await k.step("up", 16)
	k.face("up")
	await ow.call("pan_camera", Vector2(1184, 330), 0.6)

	# He grips the cable over his head.
	_pose(k, 0)
	main.call("sfx", "guard")
	await _finish(_morph(main, cable, SLACK, GRIP, 0.25))
	await dialog.say([str(scene.get("say", "Stand back."))], "Kratos")
	var dagny: Actor = npcs.get(DAGNY)
	if dagny != null:
		dagny.face("right")
		dagny.show_emote("!", 0.8)
	if player.cell.x < SPOT.x:
		player.face("right")

	# He crouches and pulls; the cage groans and the cable comes tight.
	_pose(k, 1)
	main.call("sfx", "storm_rumble")
	ow.set("cam_shake", 0.0 if quick else 1.5)
	var shake: Tween = null
	if not quick:
		shake = k.create_tween().set_loops()
		shake.tween_property(k.sprite, "position:x", 1.0, 0.05)
		shake.tween_property(k.sprite, "position:x", -1.0, 0.05)
	var strain := _morph(main, cable, GRIP, TAUT, 1.4)
	await dialog.say(_lines(ow, scene, "strain"))
	await _finish(strain)
	main.call("sfx", "sp_rattle")
	await _wait(main, 0.4)
	if shake != null:
		shake.kill()
	k.sprite.position = Vector2.ZERO

	# The heave: the cable flies up over the wheel and drops into it. BOOM.
	_pose(k, 2)
	main.call("sfx", "sp_swing")
	if not quick:
		var hop := k.create_tween()
		hop.tween_property(k.sprite, "position:y", -5.0, 0.12).set_ease(Tween.EASE_OUT)
		hop.tween_property(k.sprite, "position:y", 0.0, 0.18).set_ease(Tween.EASE_IN)
	ow.call("pan_camera", Vector2(1160, 250), 0.45)
	await _finish(_morph(main, cable, TAUT, WHIP, 0.35, Tween.TRANS_QUAD, Tween.EASE_OUT))
	await _wait(main, 0.12)
	await _finish(_morph(main, cable, WHIP, SEATED, 0.28, Tween.TRANS_QUAD, Tween.EASE_IN))
	main.call("sfx", "sp_boom")
	main.call("sfx", "heavy_hit")
	ow.set("cam_shake", 0.0 if quick else 6.0)
	ow.call("screen_flash", 0.5, 0.35)
	if not quick:
		for p: Vector2 in [Vector2(1136, 196), Vector2(1160, 222), Vector2(1160, 296), Vector2(1110, 380), Vector2(1196, 380)]:
			for i in 3:
				cable.dust.append([p + Vector2(randf_range(-6, 6), randf_range(-3, 3)), -i * 0.08])
	Story.set_flag(story, "tower_anchor_fixed")
	ow.call("_refresh_overlays")   # the seated cable picture takes over
	await dialog.say(_lines(ow, scene, "boom"))
	cable.queue_free()
	ow.set("cam_shake", 0.0)

	# Dagny pins the winch; Kratos nods and goes back into the gauntlet.
	_pose(k, -1)
	await ow.call("pan_camera", Vector2(1150, 370), 0.5)
	if dagny != null:
		dagny.face("right")
	main.call("sfx", "bump")
	await _wait(main, 0.15)
	main.call("sfx", "guard")
	await dialog.say(_lines(ow, scene, "pin"))
	k.show_emote("...", 0.9)
	await _wait(main, 0.7)
	main.call("sfx", "charge")
	if not quick:
		var fade := k.create_tween().set_parallel()
		fade.tween_property(k, "modulate", Color(tint.r * 2.0, tint.g * 2.0, tint.b * 2.0, 0.0), 0.5)
		fade.tween_property(k, "scale", Vector2(0.6, 1.3), 0.5).set_trans(Tween.TRANS_SINE)
		await fade.finished
	k.hide()
	if not quick:
		var orb := _orb(world, tint)
		orb.position = k.position + Vector2(0, -20)
		var back := orb.create_tween().set_parallel()
		back.tween_property(orb, "position", player.position + Vector2(9, -18), 0.5).set_trans(Tween.TRANS_SINE)
		back.tween_property(orb, "scale", Vector2(0.3, 0.3), 0.5)
		await back.finished
		orb.queue_free()
	main.call("sfx", "stone_socket")
	k.queue_free()
	await ow.call("pan_camera", player.position + Vector2(0, -16), 0.6)
	await dialog.say(_lines(ow, scene, "after"))
	session.erase("partner_in_scene")
	main.set("ambience_hushed", false)
	await ow.call("cinema_bars", false)
	await ow.call("release_camera", 0.4)


## A soft glowing ball in the Stone's colour (like the joining scene's, see WardenScenes.stone_light).
static func _orb(world: Node2D, tint: Color) -> Sprite2D:
	var g := Gradient.new()
	g.set_color(0, tint.lightened(0.55))
	g.set_color(1, Color(tint, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 56
	tex.height = 56
	var orb := Sprite2D.new()
	orb.texture = tex
	orb.z_index = 8
	orb.scale = Vector2(0.4, 0.4)
	world.add_child(orb)
	return orb
