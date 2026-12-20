class_name VersusLink
extends Node
## One friend battle over the online room (the rules and the turn itself are in scripts/battle/versus_battle.gd).
##
## Both games hold the same canon battle. Every step (a turn, or picking the next hero after a knock-out) each
## player who has to act sends {"k":"vs_in","n":step,"a":pick,"c":checksum}; once a game has every pick it needs for
## the step, it plays the step itself. The battle screen asks with submit() and waits with next_events().
## A player who gives up sends "vs_quit"; a friend who leaves the room loses the battle.

signal got   # new events are ready for next_events()

const STEP_WAIT := 300.0   # a friend who picks nothing for this long has gone: the battle ends

var net: OnlineClient
var peer := ""             # the friend's id in the room
var viewer := 0            # 0 = I sent the challenge (host side), 1 = I accepted it
var canon: BattleState     # the shared battle, host side first
var local: BattleState     # what this screen shows (me at side 0)
var step := 0
var desync := false
var _mine: Variant = null  # my pick for this step
var _theirs: Variant = null
var _their_sum := 0
var _early: Dictionary = {}   # their picks for a later step that came in early: step -> message
var _out: Array = []          # batches of events for the screen
var _wait_t := 0.0


static func start(net_: OnlineClient, peer_: String, viewer_: int, content: ContentDB, host_spec: Dictionary, guest_spec: Dictionary, seed: int) -> VersusLink:
	var l := VersusLink.new()
	l.name = "VersusLink"
	l.net = net_
	l.peer = peer_
	l.viewer = viewer_
	l.canon = VersusBattle.create(content, host_spec, guest_spec, seed)
	l.local = VersusBattle.view_of(l.canon, viewer_)
	net_.add_child(l)   # lives with the online client, not with a screen
	net_.said.connect(l._on_said)
	net_.peer_left.connect(l._on_left)
	return l


func opening() -> Array:
	return VersusBattle.opening(canon, viewer)


func my_name() -> String:
	return str(canon.versus_names[viewer])


func friend_name() -> String:
	return str(canon.versus_names[1 - viewer])


## I have to pick something this step (an action, or my next hero).
func needs_me() -> bool:
	return VersusBattle.phase_for(canon, viewer) in ["choose", "replace"]


func _needs(side: int) -> bool:
	var p := VersusBattle.phase_for(canon, side)
	return p in ["choose", "replace"]


## My pick for this step: an action (in my own terms: team indexes don't change between views) or a hero index.
func submit(pick: Variant) -> void:
	if not needs_me() or _mine != null:
		return
	_mine = pick
	net.say({"k": "vs_in", "n": step, "a": pick, "c": VersusBattle.checksum(canon)}, peer)
	_try_resolve()


## The next batch of events for the screen (my view). Waits for the friend if they haven't picked yet.
func next_events() -> Array:
	while _out.is_empty():
		await got
	return _out.pop_front()


func has_events() -> bool:
	return not _out.is_empty()


## I give up: the friend wins, and they're told.
func quit() -> void:
	if canon.result == "":
		net.say({"k": "vs_quit", "n": step}, peer)
		_push(VersusBattle.forfeit(canon, viewer))


func close() -> void:
	if net != null:
		if net.said.is_connected(_on_said):
			net.said.disconnect(_on_said)
		if net.peer_left.is_connected(_on_left):
			net.peer_left.disconnect(_on_left)
	queue_free()


func _process(delta: float) -> void:
	if canon == null or canon.result != "":
		return
	var friend_owes := _needs(1 - viewer) and _theirs == null
	_wait_t = _wait_t + delta if friend_owes else 0.0
	if _wait_t > STEP_WAIT or (net != null and not net.in_room() and net.status == "offline"):
		_push(VersusBattle.forfeit(canon, 1 - viewer, true))


func _on_said(from: String, d: Dictionary) -> void:
	if from != peer:
		return
	match str(d.get("k", "")):
		"vs_in":
			var n := int(d.get("n", -1))
			if n == step:
				_theirs = d.get("a")
				_their_sum = int(d.get("c", 0))
				_try_resolve()
			elif n > step:
				_early[n] = d
		"vs_quit":
			_push(VersusBattle.forfeit(canon, 1 - viewer))


func _on_left(id: String) -> void:
	if id == peer:
		_push(VersusBattle.forfeit(canon, 1 - viewer, true))


func _try_resolve() -> void:
	if canon.result != "":
		return
	var me_ok := not needs_me() or _mine != null
	var them_ok := not _needs(1 - viewer) or _theirs != null
	if not (me_ok and them_ok):
		return
	if _theirs != null and _their_sum != VersusBattle.checksum(canon):
		desync = true   # should never happen; the battle goes on, and the log says so for testing
		push_warning("Friend battle: the two games disagree at step %d" % step)
	var picks := [null, null]
	picks[viewer] = _mine
	picks[1 - viewer] = _theirs
	var ev: Array
	if canon.versus_need[0] or canon.versus_need[1]:
		ev = VersusBattle.take_picks(canon, picks)
	else:
		ev = VersusBattle.take_turn(canon, [picks[0] if picks[0] != null else {}, picks[1] if picks[1] != null else {}])
	step += 1
	_mine = null
	_theirs = null
	_push(ev)
	if _early.has(step):
		var d: Dictionary = _early[step]
		_early.erase(step)
		_on_said(peer, d)


func _push(canon_events: Array) -> void:
	if canon_events.is_empty():
		return
	VersusBattle.sync_view(canon, local, viewer)
	_out.append(VersusBattle.view_events(canon_events, viewer))
	got.emit()
