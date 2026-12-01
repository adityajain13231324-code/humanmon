class_name OverworldScreen
extends Control
## Story Mode: walking around Hopewell Town and inside its buildings (FireRed-style, 32x32 tiles at 640x360).
## Which map is shown comes from the save (story["map"]); doors and doormats swap maps (see _warp).
## Arrows/WASD walk (tap to turn), hold X or Shift to run, Z/Enter talks or reads, Esc opens the menu.
## Walk into a Blot (or let one walk into you) to battle it.

const T := 32
const WALK_TIME := 0.22
const RUN_TIME := 0.12
const MAP_PATH := "res://data/maps/%s.json"
const PEOPLE := "res://assets/overworld/people/%s.png"
const BLOT_TEX := preload("res://assets/overworld/blot.png")
const FLOWERS_TEX := preload("res://assets/overworld/anim_flowers.png")
const SPARKLE_TEX := preload("res://assets/overworld/anim_sparkle.png")
const VIEW := Vector2(640, 360)
const OPPOSITE := {"down": "up", "up": "down", "left": "right", "right": "left"}

var main: Node
var map: TownMap
var text: StoryText
var story: Dictionary = {}
var session: Dictionary = {}

var player: Actor
var npcs: Dictionary = {}    # id -> Actor
var blots: Dictionary = {}   # id -> Actor
var dialog: DialogueBox
var busy := false            # a scripted moment is running (talking, menu, battle start)
var picker_open := false     # the three starter cards are on screen

var _world: Node2D
var _actors: Node2D
var _anim: AnimLayer
var _flash: ColorRect
var _banner: PanelContainer
var _held: Array[String] = []
var _turn_timer := 0.0
var _walking := false
var _bump_cool := 0.0
var _npc_timer: Dictionary = {}
var _rng := RandomNumberGenerator.new()


class AnimLayer extends Node2D:
	## Flowers sway and the water sparkles (redrawn a few times a second).
	var flowers: Array = []
	var sparkles: Array = []
	var tick := 0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		if _t >= 0.28:
			_t = 0.0
			tick += 1
			queue_redraw()

	func _draw() -> void:
		for f in flowers:
			var fr := (tick / 2 + int(f[0]) + int(f[1])) % 2
			draw_texture_rect_region(FLOWERS_TEX, Rect2(int(f[0]) * 32, int(f[1]) * 32, 32, 32), Rect2(fr * 32, int(f[2]) * 32, 32, 32))
		for s in sparkles:
			var fr := (tick + int(s[2])) % 8
			if fr < 4:
				draw_texture_rect_region(SPARKLE_TEX, Rect2(int(s[0]) - 8, int(s[1]) - 8, 16, 16), Rect2(fr * 16, 0, 16, 16))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	_rng.seed = 7
	text = StoryText.load_file()
	story = main.get("progress").get("story", {})
	session = main.get("story_session")
	map = TownMap.load_file(MAP_PATH % str(story.get("map", Story.TOWN)))
	if not map.errors.is_empty() and str(story.get("map", "")) != Story.TOWN:
		# a broken or missing room: go back to the town, in front of home
		story["map"] = Story.TOWN
		story["pos"] = Story.HOME.duplicate()
		map = TownMap.load_file(MAP_PATH % Story.TOWN)
	var problems: Array = map.errors + text.errors
	if story.is_empty():
		problems.append("No story save found.")
	if not problems.is_empty():
		_show_problem("\n".join(problems))
		return
	_build_world()
	_build_hud()
	_update_camera()
	call_deferred("_on_enter")


func _show_problem(msg: String) -> void:
	var l := Label.new()
	l.text = "Story Mode can't start:\n" + msg + "\n\nPress Esc to go back."
	l.add_theme_font_size_override("font_size", 16)
	l.position = Vector2(20, 20)
	add_child(l)
	busy = true


# ================================================================== building the scene

func _build_world() -> void:
	var bg := ColorRect.new()
	bg.color = Color("101014") if map.indoor else Color("3a6a3a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_world = Node2D.new()
	add_child(_world)
	var ground := Sprite2D.new()
	ground.texture = load(map.ground_path)
	ground.centered = false
	_world.add_child(ground)
	_anim = AnimLayer.new()
	_anim.flowers = map.flowers
	_anim.sparkles = map.sparkles
	_world.add_child(_anim)
	_actors = Node2D.new()
	_actors.y_sort_enabled = true
	_world.add_child(_actors)
	var above := Sprite2D.new()
	above.texture = load(map.above_path)
	above.centered = false
	_world.add_child(above)
	# player
	var pos: Array = story.get("pos", Story.HOME)
	var c := Vector2i(int(pos[0]), int(pos[1]))
	if map.is_blocked(c) or map.warp_at(c).get("kind", "") == "step":
		var sp := map.spawn("home" if map.spawns.has("home") else "entrance")
		c = Vector2i(int(sp[0]), int(sp[1]))
	player = _make_actor("player", "person", load(PEOPLE % "player"), c, str(story.get("facing", "down")))
	# townspeople
	for n in map.npcs:
		if str(n.get("move", "")) == "hidden":
			continue
		var a := _make_actor(str(n["id"]), "person", load(PEOPLE % str(n["sprite"])), Vector2i(int(n["x"]), int(n["y"])), str(n["facing"]))
		a.data = n
		npcs[a.actor_id] = a
		_npc_timer[a.actor_id] = _rng.randf_range(1.0, 3.0)
	_place_npcs_for_flags()
	# Blots (beaten ones stay away until you leave Story Mode)
	for b in map.blots:
		if (session.get("beaten", []) as Array).has(str(b["id"])):
			continue
		var a := _make_actor(str(b["id"]), "blot", BLOT_TEX, Vector2i(int(b["x"]), int(b["y"])), "down")
		a.data = b
		blots[a.actor_id] = a
		_npc_timer[a.actor_id] = _rng.randf_range(0.8, 2.0)


func _make_actor(id: String, kind: String, tex: Texture2D, c: Vector2i, f: String) -> Actor:
	var a := Actor.new()
	a.actor_id = id
	_actors.add_child(a)
	a.setup(tex, kind, c, f, map)
	return a


## People who stand somewhere else once a flag is set (Ranger Kim steps aside from the gate).
func _place_npcs_for_flags() -> void:
	for id in npcs:
		var a: Actor = npcs[id]
		var n: Dictionary = a.data
		if n.has("after_flag") and Story.has(story, str(n["after_flag"])):
			var c := Vector2i(int(n["after_x"]), int(n["after_y"]))
			if a.cell != c:
				a.place(c)
				a.home = c
				a.face(str(n.get("after_facing", n["facing"])))


func _build_hud() -> void:
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", DialogueBox.box_style(Color("f4e8c8"), Color("7a5430"), 4))
	var bl := Label.new()
	bl.text = "  %s  " % map.display_name.to_upper()
	bl.add_theme_font_size_override("font_size", 18)
	bl.add_theme_color_override("font_color", Color("4a3018"))
	_banner.add_child(bl)
	_banner.position = Vector2(8, -50)
	add_child(_banner)
	dialog = DialogueBox.new()
	dialog.main = main
	add_child(dialog)
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(0, 0, 0, 1)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)


func _on_enter() -> void:
	busy = true
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.35)
	await tw.finished
	if str(session.get("banner_map", "")) != map.id:
		session["banner_map"] = map.id
		_show_banner()
	if not Story.has(story, "start_thought"):
		Story.set_flag(story, "start_thought")
		await dialog.say(StoryText.fill_all(text.lines("start_thought"), _vars()))
		_save()
	var pending: Array = session.get("pending", [])
	if not pending.is_empty():
		session["pending"] = []
		await dialog.say(StoryText.fill_all(pending, _vars()))
	busy = false


func _show_banner() -> void:
	var tw := create_tween()
	tw.tween_property(_banner, "position:y", 8.0, 0.25)
	tw.tween_interval(1.8)
	tw.tween_property(_banner, "position:y", -50.0, 0.25)


# ================================================================== every frame

func _process(delta: float) -> void:
	if player == null:
		return
	_update_camera()
	_bump_cool -= delta
	_update_others(delta)
	if busy or dialog.active or player.moving:
		return
	var dir := _held_dir()
	if dir == "":
		_walking = false
		_turn_timer = 0.0
		return
	if _turn_timer > 0.0:
		_turn_timer -= delta
		if dir != player.facing:
			player.face(dir)
			_turn_timer = 0.1
		return
	if dir != player.facing and not _walking:
		player.face(dir)
		_turn_timer = 0.1
		return
	_walking = true
	_try_step(dir)


func _update_camera() -> void:
	var center := player.position + Vector2(0, -16)
	var off := VIEW / 2.0 - center
	var msize := Vector2(map.width * T, map.height * T)
	# small rooms sit in the middle of the screen; big maps follow the player and stop at the edges
	off.x = (VIEW.x - msize.x) / 2.0 if msize.x <= VIEW.x else clampf(off.x, VIEW.x - msize.x, 0.0)
	off.y = (VIEW.y - msize.y) / 2.0 if msize.y <= VIEW.y else clampf(off.y, VIEW.y - msize.y, 0.0)
	_world.position = off.round()


func _held_dir() -> String:
	for i in range(_held.size() - 1, -1, -1):
		if Input.is_action_pressed("ui_" + _held[i]):
			return _held[i]
	for d in ["up", "down", "left", "right"]:
		if Input.is_action_pressed("ui_" + d):
			return d
	return ""


func _running() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_X)


func _unhandled_input(event: InputEvent) -> void:
	for d in ["up", "down", "left", "right"]:
		if event.is_action_pressed("ui_" + d) and not event.is_echo():
			_held.erase(d)
			_held.append(d)
		elif event.is_action_released("ui_" + d):
			_held.erase(d)
	if player == null:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			main.call("show_launch")
		return
	if busy or dialog.active or player.moving:
		return
	if event.is_action_pressed("ui_accept") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_interact()
	elif event is InputEventKey and event.pressed and not event.is_echo() and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_open_menu()


# ================================================================== moving

func _occupant(c: Vector2i) -> Actor:
	for a in npcs.values():
		if (a as Actor).cell == c:
			return a
	for a in blots.values():
		if (a as Actor).cell == c:
			return a
	if player != null and player.cell == c:
		return player
	return null


func _try_step(dir: String) -> void:
	var to: Vector2i = player.cell + TownMap.DIRS[dir]
	var who := _occupant(to)
	if who != null and who.kind == "blot":
		_start_encounter(who)
		return
	var warp := map.warp_at(to)
	if who == null and str(warp.get("kind", "")) == "door" and dir == "up":
		_warp(warp)
		return
	if map.is_blocked(to) or who != null:
		player.face(dir)
		if _bump_cool <= 0.0:
			_sfx("bump")
			_bump_cool = 0.35
			var door := map.door_at(to)
			if not door.is_empty() and dir == "up":
				_walking = false
				_read_door(door)
		return
	await player.step(dir, RUN_TIME if _running() else WALK_TIME)
	story["pos"] = [player.cell.x, player.cell.y]
	story["facing"] = player.facing
	var mat := map.warp_at(player.cell)
	if str(mat.get("kind", "")) == "step":
		_warp(mat)


## Goes through a door (or out over a doormat): fade to black, then load the other map.
func _warp(w: Dictionary) -> void:
	busy = true
	_walking = false
	_sfx("door")
	var target := TownMap.load_file(MAP_PATH % str(w.get("to", "")))
	if not target.errors.is_empty():
		await dialog.say(["(This door won't open.)"])
		busy = false
		return
	var sp := target.spawn(str(w.get("spawn", "")))
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 1.0, 0.22)
	await tw.finished
	story["map"] = target.id
	story["pos"] = [int(sp[0]), int(sp[1])]
	story["facing"] = str(sp[2])
	main.call("save_now")
	main.call("show_overworld")


func _update_others(delta: float) -> void:
	if busy or dialog.active:
		return
	for id in _npc_timer.keys():
		_npc_timer[id] = float(_npc_timer[id]) - delta
		if float(_npc_timer[id]) > 0.0:
			continue
		var a: Actor = npcs.get(id, blots.get(id))
		if a == null or a.moving:
			continue
		if a.kind == "blot":
			_npc_timer[id] = _rng.randf_range(1.0, 2.4)
			_blot_wander(a)
		else:
			var move := str(a.data.get("move", "still"))
			_npc_timer[id] = _rng.randf_range(1.6, 3.6)
			if move == "look":
				a.face(["down", "up", "left", "right"][_rng.randi() % 4])
			elif move == "wander":
				_wander(a, int(a.data.get("radius", 2)), false)


func _wander(a: Actor, radius: int, grass_only: bool) -> void:
	var dirs := ["down", "up", "left", "right"]
	var dir: String = dirs[_rng.randi() % 4]
	var to: Vector2i = a.cell + TownMap.DIRS[dir]
	if (to - a.home).length() > radius or map.is_blocked(to) or _occupant(to) != null:
		a.face(dir)
		return
	if grass_only and not map.is_tall_grass(to):
		return
	a.step(dir, WALK_TIME * 1.4)


func _blot_wander(a: Actor) -> void:
	var dirs := ["down", "up", "left", "right"]
	var dir: String = dirs[_rng.randi() % 4]
	var to: Vector2i = a.cell + TownMap.DIRS[dir]
	if to == player.cell and not player.moving:
		_start_encounter(a)   # the Blot bumps into you
		return
	if (to - a.home).length() > 2.0 or map.is_blocked(to) or _occupant(to) != null or not map.is_tall_grass(to):
		return
	a.step(dir, WALK_TIME * 1.6)


# ================================================================== talking, signs, doors

func _interact() -> void:
	var front: Vector2i = player.cell + TownMap.DIRS[player.facing]
	var who := _occupant(front)
	if who == null and map.is_counter(front):
		who = _occupant(front + TownMap.DIRS[player.facing])   # talk across the counter
	if who == null and str(map.warp_at(front).get("kind", "")) == "door" and player.facing == "up":
		_warp(map.warp_at(front))
	elif who != null and who.kind == "blot":
		_start_encounter(who)
	elif who != null:
		_talk(who)
	elif map.sign_at(front) != "":
		_read_sign(map.sign_at(front))
	elif not map.door_at(front).is_empty():
		_read_door(map.door_at(front))
	elif map.is_water(front):
		busy = true
		await dialog.say([str(text.section("world").get("water", ""))])
		busy = false


func _vars(hero_id := "") -> Dictionary:
	var id := hero_id if hero_id != "" else str(story.get("starter", ""))
	var v := {"name": str(story.get("name", Story.DEFAULT_NAME)), "hero": "your hero", "stone": ""}
	var content: ContentDB = main.get("content")
	if id != "" and content.characters.has(id):
		var d: CharacterDef = content.characters[id]
		v["hero"] = d.name
		v["stone"] = Stones.display_name(d.stone)
	return v


func _talk(a: Actor) -> void:
	busy = true
	_walking = false
	a.face(OPPOSITE[player.facing])
	var entry := text.pick_talk(a.actor_id, story.get("flags", {}))
	await dialog.say(StoryText.fill_all(entry.get("lines", []), _vars()), text.npc_name(a.actor_id))
	for f in entry.get("set", []):
		Story.set_flag(story, str(f))
	match str(entry.get("event", "")):
		"choose_starter":
			await _choose_starter(a)
		"nurse_heal":
			await _nurse_heal(a)
		"heal":
			_heal_team()
			await dialog.say(StoryText.fill_all(text.section("events").get("home_heal", []), _vars()))
		"give":
			var bag: Dictionary = story.get_or_add("bag", {})
			var gift: Dictionary = entry.get("items", {})
			for k in gift:
				bag[str(k)] = mini(int(bag.get(str(k), 0)) + int(gift[k]), 99)
			_sfx("level_up")
	if str(a.data.get("move", "still")) == "still":
		a.face(str(a.data.get("after_facing", a.data["facing"])) if a.data.has("after_flag") and Story.has(story, str(a.data["after_flag"])) else str(a.data["facing"]))
	_save()
	busy = false


func _read_sign(id: String) -> void:
	busy = true
	_walking = false
	_sfx("menu_select")
	await dialog.say(StoryText.fill_all(text.section("signs").get(id, ["..."]), _vars()))
	busy = false


func _read_door(b: Dictionary) -> void:
	busy = true
	_walking = false
	await dialog.say(StoryText.fill_all(text.section("doors").get(str(b["id"]), ["It's locked."]), _vars()))
	busy = false


# ================================================================== healing

## Your team is back to full HP (HP is otherwise carried from battle to battle).
func _heal_team() -> void:
	story.erase("hp")
	_sfx("heal")


## The Humanmon Center nurse: asks, turns to the machine, heals, bows.
func _nurse_heal(nurse: Actor) -> void:
	var ev: Dictionary = text.section("events").get("nurse_heal", {})
	var who := text.npc_name(nurse.actor_id)
	var yes: int = await dialog.choose(["YES", "NO"], 1, StoryText.fill(str(ev.get("prompt", "Shall I heal your team?")), _vars()), who)
	if yes != 0:
		await dialog.say(StoryText.fill_all(ev.get("declined", []), _vars()), who)
		return
	await dialog.say(StoryText.fill_all(ev.get("start", []), _vars()), who)
	nurse.face("right")
	await get_tree().create_timer(0.35).timeout
	_heal_team()
	for i in 3:
		_flash.color = Color(1, 0.85, 0.9, 0.35)
		await get_tree().create_timer(0.12).timeout
		_flash.color = Color(1, 1, 1, 0.0)
		await get_tree().create_timer(0.18).timeout
	nurse.face("down")
	await dialog.say(StoryText.fill_all(ev.get("done", []), _vars()), who)


# ================================================================== the starter

func _choose_starter(hale: Actor) -> void:
	var ev: Dictionary = text.section("events").get("choose_starter", {})
	var content: ContentDB = main.get("content")
	var pick := ""
	while true:
		pick = await _starter_picker(StoryText.fill(str(ev.get("prompt", "Which hero?")), _vars()))
		if pick == "":
			await dialog.say(["Take your time. Talk to me when you're ready."], text.npc_name("hale"))
			return
		var yes: int = await dialog.choose(["YES", "NO"], 1, StoryText.fill(str(ev.get("confirm", "")), _vars(pick)), text.npc_name("hale"))
		if yes == 0:
			break
	Story.give_starter(story, pick)
	_save()
	await _starter_reveal(pick, StoryText.fill_all(ev.get("appear", []), _vars(pick)))
	await dialog.say(StoryText.fill_all(ev.get("after", []), _vars(pick)), text.npc_name("hale"))
	_place_npcs_for_flags()
	_save()


## Three cards (Mind, Soul, Power). Returns the chosen id, or "" if cancelled.
func _starter_picker(prompt: String) -> String:
	var content: ContentDB = main.get("content")
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var shade_r := ColorRect.new()
	shade_r.color = Color(0, 0, 0, 0.35)
	shade_r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade_r)
	var cards: Array = []
	for i in Story.STARTERS.size():
		var id: String = Story.STARTERS[i]
		var d: CharacterDef = content.characters[id]
		var card := Panel.new()
		card.position = Vector2(34 + i * 194, 30)
		card.size = Vector2(184, 214)
		root.add_child(card)
		var head := ColorRect.new()
		head.color = Stones.color(d.stone)
		head.position = Vector2(6, 6)
		head.size = Vector2(172, 26)
		card.add_child(head)
		var stone_l := Label.new()
		stone_l.text = "%s STONE" % Stones.display_name(d.stone).to_upper()
		stone_l.add_theme_font_size_override("font_size", 15)
		stone_l.add_theme_color_override("font_color", Color("202028") if UIKit.DARK_TEXT_STONES.has(d.stone) else Color.WHITE)
		stone_l.position = Vector2(10, 9)
		card.add_child(stone_l)
		if d.sheet != "" and ResourceLoader.exists(d.sheet):
			var fs := FighterSprite.new()
			fs.set_sheet(load(d.sheet))
			fs.position = Vector2(28, 30)
			fs.size = Vector2(128, 128)
			fs.custom_minimum_size = Vector2(128, 128)
			fs.stretch_mode = TextureRect.STRETCH_SCALE
			card.add_child(fs)
			fs.play("idle")
		else:
			var orb := Panel.new()
			var st := StyleBoxFlat.new()
			st.bg_color = Stones.color(d.stone).lightened(0.25)
			st.border_color = Stones.color(d.stone).darkened(0.4)
			st.set_border_width_all(3)
			st.set_corner_radius_all(50)
			orb.add_theme_stylebox_override("panel", st)
			orb.position = Vector2(42, 46)
			orb.size = Vector2(100, 100)
			card.add_child(orb)
			var ini := Label.new()
			var initials := ""
			for w in d.name.split(" "):
				initials += w.substr(0, 1)
			ini.text = initials
			ini.add_theme_font_size_override("font_size", 34)
			ini.add_theme_color_override("font_color", Color("202028"))
			ini.position = Vector2(0, 24)
			ini.size = Vector2(100, 50)
			ini.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			orb.add_child(ini)
		var nm := Label.new()
		nm.text = d.name
		nm.add_theme_font_size_override("font_size", 18)
		nm.add_theme_color_override("font_color", Color("343444"))
		nm.position = Vector2(0, 158)
		nm.size = Vector2(184, 24)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(nm)
		var ds := Label.new()
		ds.text = d.description
		ds.add_theme_font_size_override("font_size", 11)
		ds.add_theme_color_override("font_color", Color("5a5a6a"))
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.position = Vector2(6, 182)
		ds.size = Vector2(172, 28)
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(ds)
		cards.append(card)
	var hint := Label.new()
	hint.text = "Left/Right: look    Z: choose    X: not yet"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color.WHITE)
	hint.add_theme_color_override("font_outline_color", Color("202028"))
	hint.add_theme_constant_override("outline_size", 4)
	hint.position = Vector2(0, 248)
	hint.size = Vector2(640, 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)
	dialog.active = true
	dialog.visible = true
	var prompt_box := Panel.new()
	prompt_box.add_theme_stylebox_override("panel", DialogueBox.box_style())
	prompt_box.position = DialogueBox.BOX_RECT.position
	prompt_box.size = DialogueBox.BOX_RECT.size
	root.add_child(prompt_box)
	var pl := Label.new()
	pl.text = prompt
	pl.add_theme_font_size_override("font_size", 18)
	pl.add_theme_color_override("font_color", DialogueBox.TEXT_COLOR)
	pl.position = Vector2(18, 12)
	prompt_box.add_child(pl)
	var index := 0
	var result := ""
	picker_open = true
	var start_frame := Engine.get_process_frames()
	while true:
		for i in cards.size():
			(cards[i] as Panel).add_theme_stylebox_override("panel", DialogueBox.box_style(
				Color("fff6d0") if i == index else Color("f4f4f0"),
				Color("d8a020") if i == index else Color("6a7484"), 8))
			(cards[i] as Panel).scale = Vector2.ONE
		await get_tree().process_frame
		if Engine.get_process_frames() - start_frame < 3:
			continue
		if Input.is_action_just_pressed("ui_left"):
			index = (index + 2) % 3
			_sfx("menu_move")
		elif Input.is_action_just_pressed("ui_right"):
			index = (index + 1) % 3
			_sfx("menu_move")
		elif Input.is_action_just_pressed("ui_accept"):
			_sfx("menu_select")
			result = Story.STARTERS[index]
			break
		elif Input.is_action_just_pressed("ui_cancel"):
			result = ""
			break
	picker_open = false
	dialog.active = false
	dialog.visible = false
	root.queue_free()
	await get_tree().process_frame
	return result


func _starter_reveal(id: String, lines: Array) -> void:
	var content: ContentDB = main.get("content")
	var d: CharacterDef = content.characters[id]
	_sfx("transform")
	var glow := ColorRect.new()
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.color = Stones.color(d.stone)
	glow.color.a = 0.0
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	move_child(glow, dialog.get_index())
	var tw := create_tween()
	tw.tween_property(glow, "color:a", 0.75, 0.25)
	tw.tween_property(glow, "color", Color(1, 1, 1, 0.9), 0.15)
	tw.tween_property(glow, "color", Color(Stones.color(d.stone), 0.35), 0.4)
	await tw.finished
	var pic: Control
	if d.sheet != "" and ResourceLoader.exists(d.sheet):
		var fs := FighterSprite.new()
		fs.set_sheet(load(d.sheet))
		fs.stretch_mode = TextureRect.STRETCH_SCALE
		fs.size = Vector2(192, 192)
		fs.custom_minimum_size = Vector2(192, 192)
		fs.play("idle")
		pic = fs
	else:
		var l := Label.new()
		l.text = d.name
		l.add_theme_font_size_override("font_size", 40)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color("202028"))
		l.add_theme_constant_override("outline_size", 8)
		l.size = Vector2(640, 192)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pic = l
	pic.position = Vector2((640 - pic.size.x) / 2.0, 40)
	pic.pivot_offset = pic.size / 2.0
	pic.scale = Vector2(0.2, 0.2)
	add_child(pic)
	move_child(pic, dialog.get_index())
	var t2 := create_tween()
	t2.tween_property(pic, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sfx("send_out")
	await dialog.say(lines)
	glow.queue_free()
	pic.queue_free()


# ================================================================== battles

func _start_encounter(blot: Actor) -> void:
	if busy:
		return
	busy = true
	_walking = false
	if (story.get("party", []) as Array).is_empty():
		await dialog.say(["A Blot! You have no partner to fight with... Better stay away!"])
		busy = false
		return
	player.face(TownMap.dir_name(blot.cell - player.cell) if (blot.cell - player.cell).length() == 1 else player.facing)
	blot.show_emote("!")
	_sfx("encounter")
	await get_tree().create_timer(0.7).timeout
	for i in 2:
		_flash.color = Color(1, 1, 1, 0.9)
		await get_tree().create_timer(0.07).timeout
		_flash.color = Color(1, 1, 1, 0.0)
		await get_tree().create_timer(0.07).timeout
	var tw := create_tween()
	_flash.color = Color(0, 0, 0, 0)
	tw.tween_property(_flash, "color:a", 1.0, 0.3)
	await tw.finished
	story["pos"] = [player.cell.x, player.cell.y]
	story["facing"] = player.facing
	_save()
	main.call("start_story_battle", str(blot.data["encounter"]), int(blot.data["level"]), blot.actor_id)


# ================================================================== the menu

func _open_menu() -> void:
	busy = true
	_walking = false
	_sfx("menu_select")
	while true:
		var pick: int = await dialog.choose(["TEAM", "BAG", "SAVE", "TITLE", "CLOSE"], 4, "", "", Vector2(486, 8))
		match pick:
			0:
				await dialog.say(_team_lines())
			1:
				await dialog.say(_bag_lines())
			2:
				_save()
				await dialog.say(["Your progress was saved! (The game also saves by itself.)"])
			3:
				var sure: int = await dialog.choose(["YES", "NO"], 1, "Go back to the title screen? Your progress is saved.")
				if sure == 0:
					_save()
					main.call("show_launch")
					return
			_:
				break
	busy = false


func _team_lines() -> Array:
	var party: Array = story.get("party", [])
	if party.is_empty():
		return ["You don't have a partner yet. Professor Hale might know something..."]
	var content: ContentDB = main.get("content")
	var out: Array = []
	for id in party:
		var d: CharacterDef = content.characters[str(id)]
		var lv := Progression.level_of(story, str(id))
		var rec: Dictionary = (story.get("humanmons", {}) as Dictionary).get(str(id), {})
		var moves := Progression.moves_at(d, lv).map(func(m): return content.get_move(m).name)
		var xp := "MAX" if lv >= Progression.MAX_LEVEL else "%d / %d" % [int(rec.get("xp", 0)), Progression.xp_to_next(lv)]
		var max_hp := Progression.grow(d.hp, lv)
		var hp := clampi(int((story.get("hp", {}) as Dictionary).get(str(id), max_hp)), 0, max_hp)
		out.append("%s  (%s Stone)   Lv%d   HP %d/%d   XP %s" % [d.name, Stones.display_name(d.stone), lv, hp, max_hp, xp])
		out.append("Moves: %s" % ", ".join(moves))
	return out


func _bag_lines() -> Array:
	var bag: Dictionary = story.get("bag", {})
	if bag.is_empty():
		return ["Your bag is empty."]
	var content: ContentDB = main.get("content")
	var parts: Array = []
	for k in bag:
		parts.append("%s x%d" % [content.get_item(str(k)).name, int(bag[k])])
	return ["BAG: " + ",  ".join(parts), "(Items are used during battles, from the ITEMS button.)"]


func _save() -> void:
	if player != null:
		story["pos"] = [player.cell.x, player.cell.y]
		story["facing"] = player.facing
	main.call("save_now")


func _sfx(n: String) -> void:
	main.call("sfx", n)
