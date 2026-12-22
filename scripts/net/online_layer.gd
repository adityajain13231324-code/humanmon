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
## Friend battles: the challenge I sent and am waiting on ({"id", "seed", "spec", "t"}), and the box on screen
## (WAVE / BATTLE, or a friend's challenge). While the box is up the field is paused (ow.busy).
var _ask: Dictionary = {}
## A friend's challenge: waiting for a menu to close before the YES/NO box shows ({"from", "d", "t"}), the one on
## screen now ({"from", "seed", "t"}), and the one I said YES to while the friend confirms ({"from", "seed", ...}).
var _incoming: Dictionary = {}
var _boxed: Dictionary = {}
var _accepted: Dictionary = {}
var _clock_t := 0.0
var _trade: TradeScreen
const CLOCK_EVERY := 15.0
var _box: GoldDialog
var _was_busy := false
var _rematch_from := ""     # the friend our REMATCH? box is about, while it is up
const ASK_WAIT := 30.0      # a challenge nobody answers runs out after this, on both screens
const GO_WAIT := 10.0       # after YES, how long to wait for the friend's "go"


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
	net.set_meta("layer", self)   # the client answers challenges itself while no map is on screen
	net.answer_away = true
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
	s["host"] = net.hosted
	if typeof(story) == TYPE_DICTIONARY:
		# your own clock, for friends to follow if you made the room: [day, minute, speed, weather on]
		var st: Dictionary = ow.get("main").get("settings")
		s["t"] = [int(story.get("day", 1)), snappedf(WorldTime.own_now(story, st), 0.01), WorldTime.rate(st), bool(st.get("weather", true))]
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
		if not WorldTime.shared.is_empty() and (net == null or net.status == "offline"):
			WorldTime.unshare()   # out of the room: your own time and weather again
		if not ghosts.is_empty():
			for id in ghosts.keys():
				_remove(id)
		_last_cell = Vector2i(-9999, -9999)
		return
	var p := _player()
	if p == null:
		return
	_take_online_next()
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
	_clock_t += delta
	if _clock_t >= CLOCK_EVERY and net.hosted:
		_clock_t = 0.0
		_send_state()   # your clock, now and then, so friends' days and weather stay with yours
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
	sync_clock()
	for p in peers:
		_on_peer(p)


func _on_peer(p: Dictionary) -> void:
	if not _colour.has(p["id"]):
		_colour[p["id"]] = _colour.size() % TINTS.size()
	_on_state(str(p["id"]), p.get("state", {}))


## Everyone in a room shares the room host's time of day and weather (WorldTime.shared). The host is whoever made the
## room; if they leave, the player with the lowest id takes over, the same choice in every game.
func sync_clock() -> void:
	if net == null or not net.in_room():
		return
	var leader := ""
	if not net.hosted:
		for id in net.peers.keys():
			if bool(((net.peers[id] as Dictionary).get("state", {}) as Dictionary).get("host", false)):
				leader = str(id)
				break
		if leader == "":
			var ids: Array = net.peers.keys() + [net.my_id]
			ids.sort()
			leader = str(ids[0]) if str(ids[0]) != net.my_id else ""
	if leader == "":
		WorldTime.unshare()   # it's your room: everyone follows your clock
		return
	var t: Variant = ((net.peers[leader] as Dictionary).get("state", {}) as Dictionary).get("t")
	if t is Array and (t as Array).size() == 4:
		WorldTime.share(int(t[0]), float(t[1]), float(t[2]), bool(t[3]))


func _on_state(id: String, s: Dictionary) -> void:
	sync_clock()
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
	match str(d.get("k", "")):
		"vs_ask":
			_on_challenge(from, d)
			return
		"vs_yes":
			var seed := int(d.get("seed", -1))
			if str(_ask.get("id", "")) == from and seed == int(_ask.get("seed", -2)):
				var spec: Dictionary = _ask["spec"]
				var kind := str(_ask.get("kind", "battle"))
				_ask = {}
				net.say({"k": "vs_go", "seed": seed}, from)   # the friend starts only on this, so both start or neither does
				if kind == "trade":
					_start_trade(from, d.get("own", []))
				else:
					_start_battle(from, 0, spec, d.get("spec", {}), seed)
			else:
				net.say({"k": "vs_gone", "seed": seed}, from)   # an old request (it ran out, or I asked again): don't start
			return
		"vs_go":
			if str(_accepted.get("from", "")) == from and int(d.get("seed", -1)) == int(_accepted.get("seed", -2)):
				var a := _accepted
				_accepted = {}
				if str(a.get("kind", "battle")) == "trade":
					_start_trade(from, a.get("own", []))
				else:
					_start_battle(from, 1, a["theirs"], a["mine"], int(a["seed"]))
			return
		"vs_gone":
			if str(_accepted.get("from", "")) == from:
				_accepted = {}
				_toast("That request had already run out. Ask %s again." % _peer_name(from))
			return
		"vs_cancel":
			var seed := int(d.get("seed", -1))
			if str(_incoming.get("from", "")) == from:
				_incoming = {}
			if str(_boxed.get("from", "")) == from and int(_boxed.get("seed", -2)) == seed:
				_boxed = {}
				_close_box()
				_toast("%s's request ran out." % _peer_name(from))
			return
		"vs_no":
			if str(_ask.get("id", "")) == from:
				_ask = {}
				var why := str(d.get("why", ""))
				_toast("%s %s" % [_peer_name(from), {"busy": "is busy right now. Try again in a moment.",
						"away": "is in a battle or away from the map. Ask again in a bit.",
						"version": "has a different version of the game. Both of you reload the page, then try again.",
						"team": "has no team to battle with yet."}.get(why, "said no this time.")])
			return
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
	if net == null or not net.in_room() or ghosts.is_empty() or _box != null:
		return
	# a click or a tap on a friend opens the WAVE / BATTLE box (anywhere on screen, no need to stand next to them)
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	var tap := event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	if click or tap:
		var hit := ghost_at((event as InputEventMouseButton).position if click else (event as InputEventScreenTouch).position)
		if hit != "" and _can_open():
			get_viewport().set_input_as_handled()
			open_choice(hit)
		return
	if not event.is_action_pressed("ui_accept") or event.is_echo() or not _can_open():
		return
	var p := _player()
	var front: Vector2i = p.cell + TownMap.DIRS.get(p.facing, Vector2i.ZERO)
	if ow.call("_occupant", front) != null or (ow.get("map") as TownMap).sign_at(front) != "":
		return   # a person or sign from your own story comes first
	# the friend in front of you; if nobody is, a friend right beside you (they may still be stepping in)
	var near := ""
	for id in ghosts.keys():
		var c: Vector2i = (ghosts[id]["actor"] as Actor).cell
		if c == front:
			near = id
			break
		if near == "" and maxi(absi(c.x - p.cell.x), absi(c.y - p.cell.y)) <= 1:
			near = id
	if near != "":
		get_viewport().set_input_as_handled()
		open_choice(near)


func _can_open() -> bool:
	var p := _player()
	return p != null and not p.moving and bool(ow.call("_movement_allowed"))


## The friend drawn under a screen point (a click or a tap), or "".
func ghost_at(screen_pos: Vector2) -> String:
	for id in ghosts.keys():
		var a: Actor = ghosts[id]["actor"]
		var xf := a.get_global_transform_with_canvas()
		var r := Rect2(xf * Vector2(-22, -52), Vector2.ZERO).expand(xf * Vector2(22, 10))
		if r.has_point(screen_pos):
			return id
	return ""


# ---------------------------------------------------------------- friend battles

## Facing a friend and pressing Z: WAVE, BATTLE or CANCEL.
func open_choice(id: String) -> void:
	_show_box(_peer_name(id).to_upper(), "Say hi, battle %s team against team, or trade a hero?" % _peer_name(id),
			[["WAVE", func(): _close_box(); wave(id)], ["BATTLE", func(): _close_box(); challenge(id)],
			["TRADE", func(): _close_box(); challenge(id, "trade")], ["CANCEL", _close_box]])


## A battle asked for from the room box (its BATTLE button), or a rematch after a friend battle, waits in
## main.online_next until the map is free (playtest review, Dec 21 2026: the room should lead to the duel).
func _take_online_next() -> void:
	var main: Node = ow.get("main")
	var next: Variant = main.get("online_next") if main != null else null
	if not (next is Dictionary) or (next as Dictionary).is_empty() or _box != null or _busy():
		return
	main.set("online_next", {})
	var peer := str((next as Dictionary).get("peer", ""))
	if not net.peers.has(peer) or not _incoming.is_empty() or not _boxed.is_empty() or not _ask.is_empty():
		return   # a request is already on its way (a friend's comes first)
	if str((next as Dictionary).get("kind", "")) == "rematch":
		_show_box("REMATCH?", "Battle %s again? Same teams, a new fight." % _peer_name(peer),
				[["REMATCH", func(): _rematch_from = ""; _close_box(); challenge(peer)], ["NOT NOW", func(): _rematch_from = ""; _close_box()]])
		_rematch_from = peer
	else:
		challenge(peer)


## Sends a friend a challenge with your team. The battle starts when they say yes (and both games agree).
func challenge(id: String, kind := "battle") -> void:
	if not _ask.is_empty():
		var left := int(ASK_WAIT - float(_ask["t"]))
		_toast("Still waiting for %s to answer (%ds)." % [_peer_name(str(_ask["id"])), maxi(1, left)])
		return
	if not net.peers.has(id):
		_toast("Your friend isn't in the room any more.")
		return
	var spec := VersusBattle.team_spec(_story(), _content())
	if (spec["ids"] as Array).is_empty():
		_toast("You need a team before you can %s." % ("trade" if kind == "trade" else "battle"))
		return
	_ask = {"id": id, "seed": randi() % 1000000000, "spec": spec, "t": 0.0, "kind": kind}
	var msg := {"k": "vs_ask", "kind": kind, "v": VersusBattle.VERSION, "cv": VersusBattle.content_version(_content()), "spec": spec, "seed": _ask["seed"]}
	if kind == "trade":
		msg["own"] = Trade.owned(_story())
	net.say(msg, id)
	_toast("%s request sent to %s. Waiting for an answer..." % ["Trade" if kind == "trade" else "Battle", _peer_name(id)])


func _on_challenge(from: String, d: Dictionary) -> void:
	if _rematch_from == from and _box != null:
		_rematch_from = ""
		_close_box()   # the friend asked first: their request takes the place of our REMATCH? box
	if str(_ask.get("id", "")) == from:
		# we both asked at the same moment: the lower id keeps its request, the other answers it
		if net.my_id < from:
			return
		_ask = {}
	if is_instance_valid(_trade) or not _boxed.is_empty() or not _accepted.is_empty() or not _ask.is_empty() or (not _incoming.is_empty() and str(_incoming["from"]) != from):
		net.say({"k": "vs_no", "why": "busy"}, from)   # already sorting out another battle
		return
	if int(d.get("v", 0)) != VersusBattle.VERSION or int(d.get("cv", 0)) != VersusBattle.content_version(_content()):
		net.say({"k": "vs_no", "why": "version"}, from)
		_toast("%s wants to %s, but your games are different versions. Both of you reload the page." % [_peer_name(from), "trade" if str(d.get("kind", "")) == "trade" else "battle"])
		return
	if Trade.owned(_story()).is_empty():
		net.say({"k": "vs_no", "why": "team"}, from)
		return
	# in a menu, a talk box or a scene: the question waits until you're free (or the request runs out)
	_incoming = {"from": from, "d": d, "t": 0.0}
	_offer_if_free()


## Shows a waiting challenge's YES / NO box once you're free to answer.
func _offer_if_free() -> void:
	if _incoming.is_empty() or _box != null or _busy():
		return
	var from := str(_incoming["from"])
	var d: Dictionary = _incoming["d"]
	var waited := float(_incoming["t"])
	_incoming = {}
	if not net.peers.has(from):
		return
	var seed := int(d.get("seed", 0))
	var theirs: Variant = d.get("spec", {})
	var kind := "trade" if str(d.get("kind", "battle")) == "trade" else "battle"
	_boxed = {"from": from, "seed": seed, "t": waited}
	var question := "%s wants to battle! Your team against theirs. Nothing in either save changes." % _peer_name(from)
	if kind == "trade":
		question = "%s wants to trade heroes! You each pick one, and nothing swaps until you both confirm." % _peer_name(from)
	_show_box("TRADE?" if kind == "trade" else "BATTLE!", question, [
		["YES", func():
			_boxed = {}
			_close_box()
			var mine := VersusBattle.team_spec(_story(), _content())
			_accepted = {"from": from, "seed": seed, "theirs": theirs, "mine": mine, "t": 0.0, "kind": kind, "own": d.get("own", [])}
			var yes := {"k": "vs_yes", "spec": mine, "seed": seed}
			if kind == "trade":
				yes["own"] = Trade.owned(_story())
			net.say(yes, from)
			_toast("Starting the %s with %s..." % [kind, _peer_name(from)])],
		["NO", func():
			_boxed = {}
			_close_box()
			net.say({"k": "vs_no", "why": "no"}, from)],
	])


## Clocks on challenges: requests run out on both screens, and nothing waits forever.
func _tick_challenges(delta: float) -> void:
	if not _ask.is_empty():
		_ask["t"] = float(_ask["t"]) + delta
		var gone := not net.peers.has(str(_ask.get("id", "")))
		if float(_ask["t"]) > ASK_WAIT or gone:
			if not gone:
				net.say({"k": "vs_cancel", "seed": int(_ask["seed"])}, str(_ask["id"]))
			_toast("%s didn't answer. You can ask again." % _peer_name(str(_ask["id"])) if not gone else "Your friend left the room.")
			_ask = {}
	if not _incoming.is_empty():
		_incoming["t"] = float(_incoming["t"]) + delta
		if float(_incoming["t"]) > ASK_WAIT - 2.0 or not net.peers.has(str(_incoming["from"])):
			_incoming = {}
		else:
			_offer_if_free()
	if not _boxed.is_empty():
		_boxed["t"] = float(_boxed["t"]) + delta
		if float(_boxed["t"]) > ASK_WAIT - 1.0 or not net.peers.has(str(_boxed["from"])):
			_toast("%s's request ran out." % _peer_name(str(_boxed["from"])))
			_boxed = {}
			_close_box()
	if not _accepted.is_empty():
		_accepted["t"] = float(_accepted["t"]) + delta
		if float(_accepted["t"]) > GO_WAIT or not net.peers.has(str(_accepted["from"])):
			_toast("That couldn't start with %s. Ask again." % _peer_name(str(_accepted["from"])))
			_accepted = {}


func _start_battle(peer: String, viewer: int, host_spec: Variant, guest_spec: Variant, seed: int) -> void:
	var content := _content()
	var h := VersusBattle.clean_spec(content, host_spec)
	var g := VersusBattle.clean_spec(content, guest_spec)
	if h.is_empty() or g.is_empty() or not net.peers.has(peer):
		_toast("The battle couldn't start. Try again.")
		return
	var link := VersusLink.start(net, peer, viewer, content, h, g, seed)
	ow.get("main").call("start_versus", link)


## Both said yes to a trade: the TRADE screen opens over the map (scripts/net/trade_screen.gd).
func _start_trade(peer: String, friend_owned: Variant) -> void:
	if not net.peers.has(peer):
		_toast("Your friend left. No trade.")
		return
	_close_box()
	_was_busy = bool(ow.get("busy"))
	ow.set("busy", true)
	var t := TradeScreen.new()
	t.main = ow.get("main")
	t.story = _story()
	t.net = net
	t.peer = peer
	t.friend_owned = (friend_owned as Array).map(func(x): return str(x)) if friend_owned is Array else []
	t.tree_exited.connect(func():
		if is_instance_valid(ow):
			ow.set("busy", _was_busy))
	_trade = t
	ow.add_child(t)


func _show_box(title_: String, text: String, buttons: Array) -> void:
	_close_box()
	_was_busy = bool(ow.get("busy"))
	ow.set("busy", true)   # the field waits while the box is up (and friends see you're busy)
	_box = GoldDialog.new()
	_box.name = "OnlineChoice"
	_box.title = title_
	_box.box = Rect2(150, 120, 340, 128)
	_box.add_child(GoldDialog.label(text, Rect2(166, 138, 308, 52), 13))
	var w := (300.0 - 10.0 * (buttons.size() - 1)) / buttons.size()
	var made: Array = []
	for i in buttons.size():
		var b := GoldDialog.gold_button(str(buttons[i][0]), Rect2(170 + i * (w + 10), 202, w, 30))
		b.pressed.connect(buttons[i][1])
		_box.add_child(b)
		made.append(b)
	for i in made.size():
		var b: Button = made[i]
		b.focus_neighbor_left = b.get_path_to(made[i - 1]) if i > 0 else NodePath(".")
		b.focus_neighbor_right = b.get_path_to(made[i + 1]) if i < made.size() - 1 else NodePath(".")
		b.focus_neighbor_top = NodePath(".")
		b.focus_neighbor_bottom = NodePath(".")
	_box.on_cancel = buttons.back()[1]
	ow.add_child(_box)
	(made[0] as Button).grab_focus.call_deferred()


func _close_box() -> void:
	if _box != null and is_instance_valid(_box):
		_box.name = "OnlineChoiceClosed"   # frees at the end of the frame; a box opened right after keeps the name
		_box.queue_free()
		ow.set("busy", _was_busy)
	_box = null


func _peer_name(id: String) -> String:
	return str((net.peers.get(id, {}) as Dictionary).get("name", "Your friend"))


func _story() -> Dictionary:
	var st: Variant = ow.get("story")
	return st if typeof(st) == TYPE_DICTIONARY else {}


func _content() -> ContentDB:
	return ow.get("main").get("content")


func _toast(text: String) -> void:
	var m: Variant = ow.get("main")
	if m != null and m.has_method("toast"):
		m.call("toast", text)


func wave(id := "") -> void:
	var p := _player()
	if p != null:
		p.show_emote("bond_smile", 1.2)
	net.say({"k": "emote", "e": "bond_smile", "at": id})


func _update_badge() -> void:
	if net != null and net.in_room():
		_tick_challenges(get_process_delta_time())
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
	sync_clock.call_deferred()   # the host may have left: someone else's clock leads now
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
	if net.has_meta("layer") and net.get_meta("layer") == self:
		net.remove_meta("layer")
	if not _ask.is_empty() and net.in_room():
		net.say({"k": "vs_cancel", "seed": int(_ask["seed"])}, str(_ask["id"]))   # leaving the map takes the request back
	if not _boxed.is_empty() and net.in_room():
		net.say({"k": "vs_no", "why": "away"}, str(_boxed["from"]))
	if not _accepted.is_empty() and net.in_room():
		net.say({"k": "vs_no", "why": "away"}, str(_accepted["from"]))
	for sig in [[net.joined, _on_joined], [net.peer_joined, _on_peer], [net.peer_left, _remove], [net.peer_state, _on_state], [net.said, _on_said]]:
		if (sig[0] as Signal).is_connected(sig[1]):
			(sig[0] as Signal).disconnect(sig[1])
