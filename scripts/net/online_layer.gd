class_name OnlineLayer
extends Node
## Friends in your online room, walking on this map. Mounted by the overworld screen (one per map).
##
## A friend here is a "ghost": drawn and walking with their name over their head, but never blocking a tile and
## never starting anything in your story (they are not in the screen's npcs, so _occupant() can't see them).
## Your own steps go out the same way. Each game keeps its own story: your friend may see a different Hopewell
## (other people, other doors open), and that's fine.

const PEOPLE := "res://assets/overworld/people/%s.png"
const MAX_QUEUE := 4               # a ghost this far behind skips ahead to where the friend is now
const EMOTES := ["bond_smile", "bond_hearts", "exclaim", "question", "music", "bond_flex"]   # what a friend may show over their head
const STATE_EVERY := 0.6           # at most this often, your resting spot is sent (for friends who join later)
## Friends get a tint so two players in the same clothes can be told apart (until the character creator lands).
const TINTS := [Color(0.72, 0.88, 1.3), Color(1.3, 0.8, 0.78), Color(0.82, 1.28, 0.82), Color(1.25, 1.12, 0.7)]

var ow: Node                       # the OverworldScreen
var net: OnlineClient
var ghosts: Dictionary = {}        # peer id -> {"actor": Actor, "queue": Array, "tag": Label, "busy": Label}
var _actors: Node2D
var _tags: Node2D                  # name tags drawn over the map's top layer (roofs, signs), under menus
var _last_cell := Vector2i(-9999, -9999)
var _sent_cell := Vector2i(-9999, -9999)
var _last_busy := false
var _state_t := 0.0
var _colour := {}                  # peer id -> tint index, stable while they stay in the room
var _badge: Label                  # "ONLINE  SUZY  2 players" in the corner while you're in a room


static func mount(ow_: Node, actors: Node2D) -> OnlineLayer:
	var l := OnlineLayer.new()
	l.name = "OnlineLayer"
	l.ow = ow_
	l._actors = actors
	ow_.add_child(l)
	return l


func _ready() -> void:
	_tags = Node2D.new()
	_tags.name = "OnlineNameTags"
	var w: Variant = ow.get("_world")
	if w is Node2D:
		(w as Node2D).add_child(_tags)
	else:
		_actors.add_child(_tags)
	_badge = Label.new()
	_badge.name = "OnlineBadge"
	_badge.add_theme_font_override("font", GauntletUI.font())
	_badge.add_theme_font_size_override("font_size", 11)
	_badge.add_theme_color_override("font_color", GauntletUI.GOOD)
	_badge.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.08))
	_badge.add_theme_constant_override("outline_size", 4)
	_badge.position = Vector2(8, 340)
	_badge.size = Vector2(300, 16)
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.visible = false
	ow.add_child(_badge)
	net = OnlineClient.shared()
	net.joined.connect(_on_joined)
	net.peer_joined.connect(_on_peer)
	net.peer_left.connect(_remove)
	net.peer_state.connect(_on_state)
	net.said.connect(_on_said)
	if net.in_room():
		_send_state()
		for p in net.peers.values():
			_on_peer(p)


func _map_id() -> String:
	return str(ow.get("map").id)


func _player() -> Actor:
	return ow.get("player") as Actor


func _busy() -> bool:
	var dlg: Variant = ow.get("dialog")
	return bool(ow.get("busy")) or (dlg != null and bool(dlg.get("active"))) or ow.get("menu") != null


## What friends need to know about you: where you are, which way you face, and if you're tied up.
func my_state() -> Dictionary:
	var p := _player()
	var s := {"map": _map_id(), "facing": p.facing if p != null else "down", "busy": _busy()}
	if p != null:
		s["cell"] = [p.cell.x, p.cell.y]
	var story: Variant = ow.get("story")
	if typeof(story) == TYPE_DICTIONARY and typeof(story.get("avatar")) == TYPE_DICTIONARY:
		s["look"] = AvatarLook.clean(story["avatar"])   # the Custom Hero's look, when there is one
	return s


func _send_state() -> void:
	var s := my_state()
	_sent_cell = _player().cell if _player() != null else _sent_cell
	_last_busy = bool(s["busy"])
	net.set_state(s)


func _process(delta: float) -> void:
	_update_badge()
	if net == null or not net.in_room():
		if not ghosts.is_empty():
			for id in ghosts.keys():
				_remove(id)
		_last_cell = Vector2i(-9999, -9999)
		return
	var p := _player()
	if p == null:
		return
	# your steps: a step starts the moment your cell changes (Actor takes the new cell at the start of a walk)
	if p.cell != _last_cell:
		var d := p.cell - _last_cell
		var one_step := absi(d.x) + absi(d.y) in [1, 2] and _last_cell.x > -9999
		if one_step and p.moving:
			net.say({"k": "step", "m": _map_id(), "f": [_last_cell.x, _last_cell.y], "c": [p.cell.x, p.cell.y],
					"dir": p.facing, "n": int(p.get("_walk_ticks")), "hop": p.hopping})
		else:
			_send_state()
		_last_cell = p.cell
	_state_t += delta
	var b := _busy()
	if b != _last_busy or (not p.moving and p.cell != _sent_cell and _state_t >= STATE_EVERY):
		_state_t = 0.0
		_send_state()
	# your friends' steps, and their name tags following them
	for id in ghosts.keys():
		var g: Dictionary = ghosts[id]
		_advance_ghost(g)
		var a: Actor = g["actor"]
		(g["tag"] as Label).position = a.position + Vector2(-48, -66)
		(g["busy"] as Label).position = a.position + Vector2(-16, -80)


# ---------------------------------------------------------------- friends

func _on_joined(_room: String, peers: Array) -> void:
	_send_state()
	for p in peers:
		_on_peer(p)


func _on_peer(p: Dictionary) -> void:
	if not _colour.has(p["id"]):
		_colour[p["id"]] = _colour.size() % TINTS.size()
	_on_state(str(p["id"]), p.get("state", {}))


func _on_state(id: String, s: Dictionary) -> void:
	if str(s.get("map", "")) != _map_id() or typeof(s.get("cell")) != TYPE_ARRAY or (s["cell"] as Array).size() != 2:
		_remove(id)
		return
	var cell := Vector2i(int(s["cell"][0]), int(s["cell"][1]))
	var g: Dictionary = ghosts.get(id, {})
	if g.is_empty():
		g = _make_ghost(id, cell, str(s.get("facing", "down")))
	var a: Actor = g["actor"]
	if not a.moving and (g["queue"] as Array).is_empty() and a.cell != cell:
		a.place(cell)
	if not a.moving:
		a.face(str(s.get("facing", a.facing)))
	(g["busy"] as Label).visible = bool(s.get("busy", false))
	_apply_look(g, s.get("look"))


## A friend playing as a Custom Hero shows as their own hero (no tint); everyone else as the usual one, tinted.
func _apply_look(g: Dictionary, look: Variant) -> void:
	var clean := AvatarLook.clean(look) if typeof(look) == TYPE_DICTIONARY and not (look as Dictionary).is_empty() else {}
	var key := AvatarLook.key(clean) if not clean.is_empty() else ""
	if str(g.get("look_key", "")) == key:
		return
	g["look_key"] = key
	var a: Actor = g["actor"]
	if clean.is_empty():
		a.sprite.texture = load(PEOPLE % "player")
		a.sprite.modulate = TINTS[int(_colour.get(str(g.get("id", "")), 0))]
	else:
		a.sprite.texture = AvatarPainter.texture(clean, "walk")
		a.sprite.modulate = Color.WHITE


func _on_said(from: String, d: Dictionary) -> void:
	if str(d.get("k", "")) == "emote":
		var e := str(d.get("e", ""))
		var friend: Dictionary = ghosts.get(from, {})
		if EMOTES.has(e) and not friend.is_empty():
			(friend["actor"] as Actor).show_emote(e, 1.2)
		return
	if str(d.get("k", "")) != "step":
		return
	if str(d.get("m", "")) != _map_id():
		return
	var g: Dictionary = ghosts.get(from, {})
	if g.is_empty():
		var c: Array = d.get("c", [])
		if c.size() != 2:
			return
		g = _make_ghost(from, Vector2i(int(c[0]), int(c[1])), str(d.get("dir", "down")))
		return
	var q: Array = g["queue"]
	q.append(d)
	if q.size() > MAX_QUEUE:
		# far behind (a slow network or a busy frame): jump to the newest spot instead of replaying old steps
		var last: Dictionary = q.back()
		q.clear()
		var a: Actor = g["actor"]
		var to: Array = last.get("c", [a.cell.x, a.cell.y])
		a.place(Vector2i(int(to[0]), int(to[1])))
		a.face(str(last.get("dir", a.facing)))


func _advance_ghost(g: Dictionary) -> void:
	var a: Actor = g["actor"]
	var q: Array = g["queue"]
	if a.moving or q.is_empty():
		return
	var d: Dictionary = q.pop_front()
	var f: Array = d.get("f", [])
	var c: Array = d.get("c", [])
	var dir := str(d.get("dir", "down"))
	if f.size() != 2 or c.size() != 2 or not TownMap.DIRS.has(dir):
		return
	var from := Vector2i(int(f[0]), int(f[1]))
	var to := Vector2i(int(c[0]), int(c[1]))
	if a.cell != from:
		a.place(from)
	var ticks := clampi(int(d.get("n", 16)), 4, 32)
	var dist := absi(to.x - from.x) + absi(to.y - from.y)
	if dist == 2 and bool(d.get("hop", false)):
		a.begin_hop(dir, ticks)
		a.set("_self_walk", true)
	elif dist == 1 and from + TownMap.DIRS[dir] == to:
		a.step(dir, ticks)
	else:
		a.place(to)
		a.face(dir)


## Z while facing a friend (and nobody from your story in the way): wave hello. They see it over your head too.
func _unhandled_input(event: InputEvent) -> void:
	if net == null or not net.in_room() or ghosts.is_empty():
		return
	if not event.is_action_pressed("ui_accept") or event.is_echo():
		return
	var p := _player()
	if p == null or p.moving or not bool(ow.call("_movement_allowed")):
		return
	var front: Vector2i = p.cell + TownMap.DIRS.get(p.facing, Vector2i.ZERO)
	if ow.call("_occupant", front) != null or (ow.get("map") as TownMap).sign_at(front) != "":
		return   # a person or sign from your own story comes first
	for id in ghosts.keys():
		if (ghosts[id]["actor"] as Actor).cell == front:
			get_viewport().set_input_as_handled()
			wave(id)
			return


func wave(id := "") -> void:
	var p := _player()
	if p != null:
		p.show_emote("bond_smile", 1.2)
	net.say({"k": "emote", "e": "bond_smile", "at": id})


func _update_badge() -> void:
	if _badge == null:
		return
	var show := net != null and (net.in_room() or net.status == "reconnecting") and not _busy()
	_badge.visible = show
	if not show:
		return
	if net.status == "reconnecting":
		_badge.text = "ONLINE  reconnecting..."
		_badge.add_theme_color_override("font_color", GauntletUI.WARN)
	else:
		var n := net.peers.size() + 1
		_badge.text = "ONLINE  %s  %d player%s" % [net.room, n, "" if n == 1 else "s"]
		_badge.add_theme_color_override("font_color", GauntletUI.GOOD)


func _make_ghost(id: String, cell: Vector2i, facing: String) -> Dictionary:
	var a := Actor.new()
	a.actor_id = "online_" + id
	_actors.add_child(a)
	a.setup(load(PEOPLE % "player"), "person", cell, facing if TownMap.DIRS.has(facing) else "down", ow.get("map"))
	a.sprite.modulate = TINTS[int(_colour.get(id, 0))]
	var peer: Dictionary = net.peers.get(id, {})
	var tag := Label.new()
	tag.text = str(peer.get("name", "Friend"))
	tag.add_theme_font_override("font", GauntletUI.font())
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color", GauntletUI.GOLD_HI)
	tag.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1))
	tag.add_theme_constant_override("outline_size", 4)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.size = Vector2(96, 14)
	tag.position = a.position + Vector2(-48, -66)
	_tags.add_child(tag)
	var dots := Label.new()
	dots.text = "..."
	dots.add_theme_font_override("font", GauntletUI.font())
	dots.add_theme_font_size_override("font_size", 12)
	dots.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1))
	dots.add_theme_constant_override("outline_size", 4)
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dots.size = Vector2(32, 14)
	dots.position = a.position + Vector2(-16, -80)
	dots.visible = false
	_tags.add_child(dots)
	var g := {"actor": a, "queue": [], "tag": tag, "busy": dots, "id": id}
	ghosts[id] = g
	return g


func _remove(id: String) -> void:
	var g: Dictionary = ghosts.get(id, {})
	if g.is_empty():
		return
	ghosts.erase(id)
	for k in ["actor", "tag", "busy"]:
		if is_instance_valid(g[k]):
			(g[k] as Node).queue_free()
	if not net.peers.has(id):
		_colour.erase(id)


func _exit_tree() -> void:
	if net == null:
		return
	for sig in [[net.joined, _on_joined], [net.peer_joined, _on_peer], [net.peer_left, _remove], [net.peer_state, _on_state], [net.said, _on_said]]:
		if (sig[0] as Signal).is_connected(sig[1]):
			(sig[0] as Signal).disconnect(sig[1])
