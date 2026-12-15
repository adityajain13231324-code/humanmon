class_name PagodaScenes
extends RefCounted
## What you see inside the Pagoda (rules: scripts/game/pagoda.gd): the red rope across the stairs up until the
## floor's guardian is beaten, the six-lantern climb meter at the top of the screen, the rope dropping and a
## lantern lighting after a win, the floor plaque, and the walk back down after the roof.

const LANTERNS := "res://assets/ui/pagoda_lanterns.png"   # 6 columns x 2 rows: unlit on top, lit below
## Each floor's rope, cut out of the owner's picture at the size of the whole room (tools/make_pagoda_and_kogane_rooms.py).
const ROPE := "res://assets/overworld/pagoda/%s_rope.png"
const PLAQUE := "res://assets/ui/pagoda_plaque.png"   # the owner's wooden floor plaque (300x65)


## Called whenever the map's people are placed: adds the rope and the lantern meter (once per map screen).
static func dress(main: Node, ow: Control) -> void:
	var map: TownMap = ow.get("map")
	var i := Pagoda.floor_index(map.id)
	if i < 0 or ow.has_node("PagodaMeter"):
		return
	var story: Dictionary = ow.get("story")
	var session: Dictionary = main.get("story_session")
	var just_won := int(session.get("pagoda_won", -1)) == i
	if i < Pagoda.MAPS.size() - 1 and (not Pagoda.floor_won(story, i) or just_won):
		var rope := _make_rope(map)
		if rope != null:
			rope.name = "PagodaRope"
			(ow.get("_world") as Node2D).add_child(rope)
	var meter := Meter.new()
	meter.name = "PagodaMeter"
	meter.story = story
	meter.hold = i if just_won else -1   # this floor's lantern lights in front of you
	meter.quick = bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	ow.add_child(meter)
	var dialog: Node = ow.get("dialog")
	if dialog != null:
		ow.move_child(meter, dialog.get_index())   # under the text box


## After the map has faded in (and the guardian has said their piece): drop the rope, light the lantern.
## On the roof after the final: everyone walks back down. Returns once you can move again.
static func on_enter(main: Node, ow: Control) -> void:
	var map: TownMap = ow.get("map")
	var i := Pagoda.floor_index(map.id)
	if i < 0:
		return
	var session: Dictionary = main.get("story_session")
	var story: Dictionary = ow.get("story")
	var quick := bool((main.get("settings") as Dictionary).get("reduced_motion", false))
	if int(session.get("pagoda_won", -1)) == i:
		session.erase("pagoda_won")
		var rope: Node2D = null
		for c in (ow.get("_world") as Node2D).get_children():
			if c.name == "PagodaRope":
				rope = c
		if rope != null:
			main.call("sfx", "rope_drop")
			if quick:
				rope.queue_free()
			else:
				var tw := rope.create_tween().set_parallel()
				tw.tween_property(rope, "position:y", rope.position.y + 10.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_property(rope, "modulate:a", 0.0, 0.35)
				await tw.finished
				rope.queue_free()
		var meter: Meter = ow.get_node_or_null("PagodaMeter")
		if meter != null:
			main.call("sfx", "lantern_light")
			await meter.light()
		if i < Pagoda.MAPS.size() - 1:
			if not bool(main.call("jingle", "pagoda_floor_jingle")):
				main.call("sfx", "star")
			var dialog: DialogueBox = ow.get("dialog")
			await dialog.say(["The red rope falls away. The stairs to the next floor are open."])
		var tea: Array = session.get("pagoda_tea", [])
		session.erase("pagoda_tea")
		if not tea.is_empty():
			main.call("sfx", "tea_pour")
			await (ow.get("dialog") as DialogueBox).say(tea)
	if Pagoda.is_roof(map.id) and Story.has(story, Pagoda.CLEARED_FLAG):
		await walk_down(main, ow)


## The floor's name on the owner's wooden plaque, under the lantern meter, for two seconds (instead of the usual
## place banner, which would sit on top of the meter).
static func show_plaque(main: Node, ow: Control) -> void:
	var map: TownMap = ow.get("map")
	var i := Pagoda.floor_index(map.id)
	if i < 0:
		return
	var old := ow.get_node_or_null("PagodaPlaque")
	if old != null:
		old.free()
	var fl: Dictionary = Pagoda.FLOORS[i]
	var title := ("THE ROOF" if Pagoda.is_roof(map.id) else "FLOOR %d" % (i + 1)) + "  ·  " + str(fl["hall"]).to_upper()
	var box := Control.new()
	box.name = "PagodaPlaque"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var size := Vector2(300, 65)
	if ResourceLoader.exists(PLAQUE, "Texture2D"):
		var pic := TextureRect.new()
		pic.texture = load(PLAQUE)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = pic.texture.get_size()
		box.add_child(pic)
	else:
		var panel := Panel.new()
		panel.add_theme_stylebox_override("panel", DialogueBox.box_style(Color("5a3220"), Color("d4a640"), 3))
		panel.size = Vector2(300, 44)
		size = panel.size
		box.add_child(panel)
	var label := Label.new()
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2(0, 0)
	label.size = Vector2(size.x, size.y * 0.78)   # the tassels hang below the board
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color("f4e2b8"))
	label.add_theme_color_override("font_outline_color", Color("2a160c"))
	label.add_theme_constant_override("outline_size", 4)
	box.add_child(label)
	box.size = size
	var y := 46.0   # just under the lanterns
	box.position = Vector2(roundf((640.0 - size.x) / 2.0), y - (0.0 if _quick(main) else 8.0))
	box.modulate.a = 0.0
	ow.add_child(box)
	var dialog: Node = ow.get("dialog")
	if dialog != null:
		ow.move_child(box, dialog.get_index())   # under the text box
	var tw := box.create_tween()
	tw.set_parallel()
	tw.tween_property(box, "modulate:a", 1.0, 0.25)
	if not _quick(main):
		tw.tween_property(box, "position:y", y, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(1.8)
	tw.chain().tween_property(box, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(box.queue_free)


static func _quick(main: Node) -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


## After the final: the keeper's words, then out through the hatch to the Pagoda door (no "leave?" question).
static func walk_down(_main: Node, ow: Control) -> void:
	var dialog: DialogueBox = ow.get("dialog")
	await dialog.say([
		"The six lanterns of the Pagoda burn together for the first time in years.",
		"Keeper: The roof is yours, and so is the guardian who waited there. Come. I'll walk you down.",
	])
	var town := TownMap.load_file("res://data/maps/%s.json" % Pagoda.TOWN)
	ow.call("_warp", {"x": -1, "y": -1, "kind": "step", "to": Pagoda.TOWN, "spawn": Pagoda.DOOR_SPAWN if town.spawns.has(Pagoda.DOOR_SPAWN) else "entrance", "pagoda_done": true})


## The rope: the owner's picture if there is one (as big as the room, laid over it), else two posts and a sagging
## red cord across the two tiles in front of the stairs up (the door warps with "dir" up on the back wall).
static func _make_rope(map: TownMap) -> Node2D:
	var own := ROPE % map.id
	if ResourceLoader.exists(own, "Texture2D"):
		var whole := Node2D.new()
		var pic := Sprite2D.new()
		pic.texture = load(own)
		pic.centered = false
		whole.add_child(pic)
		return whole
	var cells: Array = []
	for w in map.warps:
		if str(w.get("kind", "")) == "door" and str(w.get("dir", "up")) == "up" and Pagoda.is_inside(str(w.get("to", ""))):
			cells.append(Vector2i(int(w["x"]), int(w["y"])))
	if cells.is_empty():
		return null
	var x0 := 9999
	var x1 := -1
	var y := 0
	for c: Vector2i in cells:
		x0 = mini(x0, c.x)
		x1 = maxi(x1, c.x)
		y = c.y
	var root := Node2D.new()
	root.position = Vector2(x0 * 32, (y + 1) * 32 - 4)
	var width := float((x1 - x0 + 1) * 32)
	for px in [2.0, width - 6.0]:
		var post := ColorRect.new()
		post.color = Color("5a3220")
		post.position = Vector2(px, -18)
		post.size = Vector2(4, 20)
		root.add_child(post)
		var cap := ColorRect.new()
		cap.color = Color("d4a640")
		cap.position = Vector2(px - 1, -20)
		cap.size = Vector2(6, 3)
		root.add_child(cap)
	var cord := Line2D.new()
	cord.width = 3.0
	cord.default_color = Color("c8302a")
	for k in 9:
		var t := float(k) / 8.0
		cord.add_point(Vector2(4.0 + t * (width - 8.0), -15.0 + sin(t * PI) * 6.0))
	root.add_child(cord)
	return root


## Six lanterns along the top of the screen, one per floor, lit in that floor's Stone colour once it is won.
class Meter extends Control:
	var story: Dictionary
	var hold := -1        # a lantern drawn unlit until light() is called
	var quick := false
	var _k := 1.0         # 0..1 brightness of the lantern being lit
	var _tex: Texture2D
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if ResourceLoader.exists(PagodaScenes.LANTERNS, "Texture2D"):
			_tex = load(PagodaScenes.LANTERNS)
		if hold >= 0:
			_k = 0.0

	func light() -> void:
		if hold < 0:
			return
		if quick:
			_k = 1.0
		else:
			var tw := create_tween()
			tw.tween_property(self, "_k", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
			await tw.finished
		hold = -1
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var n := Pagoda.MAPS.size()
		var size := Vector2(22, 32)   # one lantern in assets/ui/pagoda_lanterns.png
		var gap := 6.0
		var w := n * size.x + (n - 1) * gap
		var x0 := (640.0 - w) / 2.0
		var y := 6.0
		draw_rect(Rect2(x0 - 8, y - 3, w + 16, size.y + 6), Color(0.06, 0.04, 0.05, 0.55))
		for i in n:
			var lit := Pagoda.floor_won(story, i)
			var k := 1.0
			if i == hold:
				k = _k
			elif not lit:
				k = 0.0
			var r := Rect2(x0 + i * (size.x + gap), y, size.x, size.y)
			var col := Stones.color(str(Pagoda.FLOORS[i]["stone"]))
			if _tex != null:
				var cw := _tex.get_width() / 6.0
				var ch := _tex.get_height() / 2.0
				draw_texture_rect_region(_tex, r, Rect2(i * cw, 0, cw, ch))
				if k > 0.0:
					draw_texture_rect_region(_tex, r, Rect2(i * cw, ch, cw, ch), Color(1, 1, 1, k))
			else:
				var body := Rect2(r.position + Vector2(3, 5), Vector2(size.x - 6, size.y - 9))
				draw_rect(Rect2(r.position + Vector2(6, 1), Vector2(size.x - 12, 4)), Color("3a2418"))
				draw_rect(body, Color("2a2228"))
				if k > 0.0:
					draw_rect(body, Color(col, k))
				draw_rect(body, Color("d4a640"), false, 1.0)
				draw_rect(Rect2(r.position + Vector2(6, size.y - 4), Vector2(size.x - 12, 3)), Color("3a2418"))
			if k > 0.0:
				var flick := 0.0 if quick else sin(_t * 5.0 + i) * 0.08
				draw_circle(r.get_center() + Vector2(0, 2), 15.0, Color(col, (0.22 + flick) * k))
