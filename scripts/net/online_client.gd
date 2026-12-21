class_name OnlineClient
extends Node
## Talks to the HUMANMON room server (tools/online_server). One copy lives under the scene tree's root, so it
## stays connected while the overworld screen is rebuilt for each map. Get it with OnlineClient.shared().
##
## Two ways to reach the server, both over HTTPS (port 443, TCP only), so strict networks like college wifi work:
##   - a WebSocket (fast), tried first;
##   - plain HTTPS requests ("long polling"), used when the network or a proxy blocks WebSockets.
## Before either, a normal web request wakes the server up (Render's free plan sleeps after 15 quiet minutes and
## takes about a minute to wake).
##
## Nothing here touches the story or the save. The game only shares where you stand, your steps and your look.

signal status_changed(status: String, detail: String)
signal joined(room: String, peers: Array)
signal peer_joined(peer: Dictionary)
signal peer_left(id: String)
signal peer_state(id: String, state: Dictionary)
signal said(from: String, d: Dictionary)
signal failed(code: String, text: String)

const VERSION := 1
const CONFIG := "res://data/online.json"
const WAKE_TIMEOUT := 150.0     # Render's free plan naps after 15 idle minutes and can take a minute or more to wake
const PREWAKE_EVERY := 120.0    # the game pokes the server at most this often while nobody is online (see prewake)
const WS_OPEN_TIMEOUT := 8.0
const POLL_TIMEOUT := 35.0      # the server holds a poll for up to 20 s
const PING_EVERY := 5.0
const RECONNECT_TRIES := 4

const MESSAGES := {
	"no_server": "No online server is set up yet.",
	"unreachable": "The online server didn't answer in time. It naps when nobody has played for a while: press HOST or JOIN again in a few seconds. If it keeps failing, check your internet (on college wifi, open any web page first).",
	"no_room": "No room with that code yet. Check the letters, or wait until your friend's screen shows the code, then press JOIN again.",
	"room_closed": "That room has closed. Ask your friend to HOST A ROOM again and send you the new code.",
	"room_full": "That room already has 4 players.",
	"version": "Your game and the online server are different versions. Get the newest game.",
	"server_full": "The online server is full right now. Try again soon.",
	"lost": "Lost the connection to the room.",
}

## offline | waking | connecting | joining | in_room | reconnecting
var status := "offline"
var transport := ""             # "ws" or "poll" once connected
var server := ""                # base URL, like https://humanmon-online.onrender.com
var force_poll := false         # tests (and an emergency switch): skip the WebSocket and poll straight away
var room := ""
var my_id := ""
var my_name := ""
var my_state: Dictionary = {}
var peers: Dictionary = {}      # id -> {"id", "name", "state"}

var _gen := 0                   # bumps for every new connection, so late answers from an old one are ignored
var _ws: WebSocketPeer
var _sid := ""
var _out: Array = []
var _rx: HTTPRequest
var _tx: HTTPRequest
var _tx_busy := false
var _rx_busy := false
var _http_fail := 0
var _ping_t := 0.0
var _make_room := false         # the next join may recreate its old code (after a dropped connection)
var _prewoke_ms := -1000000     # when prewake last poked the server


## The one client for the whole game.
static var _shared: OnlineClient

static func shared() -> OnlineClient:
	var tree := Engine.get_main_loop() as SceneTree
	var c := tree.root.get_node_or_null("OnlineClient") as OnlineClient
	if c == null and is_instance_valid(_shared) and not _shared.is_queued_for_deletion():
		c = _shared   # made earlier this frame and still waiting to be added: never make a second one
	if c == null:
		c = OnlineClient.new()
		c.name = "OnlineClient"
		tree.root.add_child.call_deferred(c)
	_shared = c
	return c


## Where the server is: --online-server=URL on the command line, the HUMANMON_SERVER environment variable,
## ?server=URL on the web page, or "server" in data/online.json. "" when none is set.
static func configured_server() -> String:
	var url := ""
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if str(arg).begins_with("--online-server="):
			url = str(arg).trim_prefix("--online-server=")
	if url == "":
		url = OS.get_environment("HUMANMON_SERVER")
	if url == "" and OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('server') || ''", true)
		url = str(v) if v != null else ""
	if url == "" and FileAccess.file_exists(CONFIG):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		if typeof(data) == TYPE_DICTIONARY:
			url = str(data.get("server", ""))
	return clean_url(url)


static func clean_url(url: String) -> String:
	url = url.strip_edges().trim_suffix("/")
	if not (url.begins_with("http://") or url.begins_with("https://")):
		return ""
	return url


static func message_for(code: String) -> String:
	return str(MESSAGES.get(code, "Something went wrong online (%s)." % code))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keep talking while a menu pauses the game
	_rx = HTTPRequest.new()
	_rx.timeout = POLL_TIMEOUT
	add_child(_rx)
	_tx = HTTPRequest.new()
	_tx.timeout = 15.0
	add_child(_tx)
	if server == "":
		server = configured_server()


## Pokes the server awake in the background, so it is ready by the time a player opens the online menu. Render's
## free plan sleeps after 15 idle minutes and takes about a minute to wake; the game calls this when it starts and
## when a menu that leads online opens. One plain GET (a sleeping Render service wakes on any request, even one a
## browser then refuses to read). Never more than once every PREWAKE_EVERY seconds, and not while connected.
func prewake() -> void:
	if not is_inside_tree():
		await ready
	if server == "":
		server = configured_server()
	if server == "" or status != "offline" or DisplayServer.get_name() == "headless":
		return   # (headless: tests and tools never poke the real server)
	var now := Time.get_ticks_msec()
	if now - _prewoke_ms < int(PREWAKE_EVERY * 1000.0):
		return
	_prewoke_ms = now
	var req := HTTPRequest.new()
	req.timeout = 30.0
	add_child(req)
	req.request_completed.connect(func(_a, _b, _c, _d): req.queue_free())
	if req.request(server + "/", [], HTTPClient.METHOD_GET) != OK:
		req.queue_free()


## A game (not a test helper) answers friend battle requests itself while no map is on screen (set by OnlineLayer).
var answer_away := false
## True when this game made the room (its clock is the one everyone in the room shares).
var hosted := false


func in_room() -> bool:
	return status == "in_room" and room != ""


func busy() -> bool:
	return status in ["waking", "connecting", "joining", "reconnecting"]


## Makes a new room. Its 4 letter code arrives with `joined`.
func host(player_name: String, state: Dictionary) -> void:
	hosted = true
	var s := state.duplicate(true)
	s["host"] = true
	_start("", player_name, s, false)


## Joins a friend's room by its code.
func join(code: String, player_name: String, state: Dictionary) -> void:
	hosted = false
	var s := state.duplicate(true)
	s["host"] = false
	_start(code.strip_edges().to_upper(), player_name, s, false)


func leave() -> void:
	_gen += 1
	hosted = false
	WorldTime.unshare()   # back to your own clock and weather
	if transport == "ws" and _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify({"t": "leave"}))
		_ws.close(1000, "left")
	elif transport == "poll" and _sid != "":
		_post_now({"sid": _sid, "msgs": [{"t": "leave"}], "wait": 0})
	_reset()
	_set_status("offline", "")


## Tells the others where you are and what you look like (map, cell, facing, busy, look...).
func set_state(state: Dictionary) -> void:
	my_state = state.duplicate(true)
	if in_room():
		_send({"t": "state", "s": my_state})


## A message to everyone in the room (or to one player): steps, waves, later battle moves.
func say(d: Dictionary, to := "") -> void:
	if not in_room():
		return
	var m := {"t": "say", "d": d}
	if to != "":
		m["to"] = to
	_send(m)


# ---------------------------------------------------------------- connecting

func _start(code: String, player_name: String, state: Dictionary, reconnect: bool) -> void:
	if not is_inside_tree():
		await ready
	if server == "":
		server = configured_server()
	if server == "":
		_set_status("offline", "")
		failed.emit("no_server", message_for("no_server"))
		return
	var keep_peers := reconnect
	_reset(keep_peers)
	_gen += 1
	var gen := _gen
	my_name = player_name
	my_state = state.duplicate(true)
	_make_room = reconnect and code != ""
	_set_status("reconnecting" if reconnect else "waking", "Waking up the online server...")
	var awake := await _wake(gen)
	if gen != _gen:
		return
	if not awake:
		if reconnect:
			return   # _drop() tries again
		_set_status("offline", "")
		failed.emit("unreachable", message_for("unreachable"))
		return
	var join_msg := {"t": "join", "v": VERSION, "room": code, "name": my_name, "s": my_state}
	if _make_room:
		join_msg["make"] = true
	if not force_poll:
		_set_status("reconnecting" if reconnect else "connecting", "Connecting...")
		if await _open_ws(gen):
			if gen != _gen:
				return
			transport = "ws"
			_set_status("reconnecting" if reconnect else "joining", "Joining...")
			_ws.send_text(JSON.stringify(join_msg))
			return
		if gen != _gen:
			return
	# WebSockets are blocked here (or switched off): plain HTTPS requests instead
	transport = "poll"
	_set_status("reconnecting" if reconnect else "joining", "Joining...")
	_out.append(join_msg)
	_pump_tx()


## A plain GET of the server's front page (same answer as /health), retried until the server answers or WAKE_TIMEOUT runs out.
func _wake(gen: int) -> bool:
	var started := Time.get_ticks_msec()
	while gen == _gen and Time.get_ticks_msec() - started < WAKE_TIMEOUT * 1000.0:
		var secs := int((Time.get_ticks_msec() - started) / 1000.0)
		if secs >= 4 and status in ["waking", "reconnecting"]:
			_set_status(status, "Waking up the online server... %ds" % secs)
		var req := HTTPRequest.new()
		req.timeout = 20.0
		add_child(req)
		# "/" and not "/health": browser ad blockers (Brave's own shields) block requests to other sites' /health
		# no extra headers: in a browser any header makes this a cross-site "preflight" request (the server answers
		# with no-store anyway)
		var err := req.request(server + "/", [], HTTPClient.METHOD_GET)
		if err == OK:
			var r: Array = await req.request_completed
			req.queue_free()
			if int(r[0]) == HTTPRequest.RESULT_SUCCESS and int(r[1]) == 200:
				var data: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
				if typeof(data) == TYPE_DICTIONARY and str(data.get("game", "")) == "humanmon":
					return true
		else:
			req.queue_free()
		await get_tree().create_timer(2.0, true, false, true).timeout
	return false


func _open_ws(gen: int) -> bool:
	var url := server.replace("https://", "wss://").replace("http://", "ws://") + "/ws"
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 18
	if _ws.connect_to_url(url) != OK:
		return false
	var started := Time.get_ticks_msec()
	while gen == _gen and Time.get_ticks_msec() - started < WS_OPEN_TIMEOUT * 1000.0:
		_ws.poll()
		var s := _ws.get_ready_state()
		if s == WebSocketPeer.STATE_OPEN:
			return true
		if s == WebSocketPeer.STATE_CLOSED:
			return false
		await get_tree().process_frame
	if _ws != null:
		_ws.close()
	return false


func _reset(keep_peers := false) -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	transport = ""
	_sid = ""
	_out.clear()
	_tx_busy = false
	_rx_busy = false
	_http_fail = 0
	if _rx != null:
		_rx.cancel_request()
	if _tx != null:
		_tx.cancel_request()
	if not keep_peers:
		room = ""
		my_id = ""
		for id in peers.keys():
			peer_left.emit(id)
		peers.clear()


## The connection dropped while in a room: come back to the same room code, a few times, then give up.
func _drop() -> void:
	if status == "reconnecting":
		transport = ""   # a reconnect attempt failed: the loop below (already running) tries again
		return
	if status != "in_room":
		_reset()
		_set_status("offline", "")
		failed.emit("lost", message_for("lost"))
		return
	var code := room
	var gen_before := _gen
	for attempt in RECONNECT_TRIES:
		_set_status("reconnecting", "Connection lost. Reconnecting...")
		await get_tree().create_timer(1.0 + attempt * 2.0, true, false, true).timeout
		if _gen != gen_before:
			return   # the player left or started something else meanwhile
		_start(code, my_name, my_state, true)
		gen_before = _gen
		var waited := 0.0
		while waited < WAKE_TIMEOUT + WS_OPEN_TIMEOUT + 5.0 and _gen == gen_before and status == "reconnecting":
			await get_tree().create_timer(0.5, true, false, true).timeout
			waited += 0.5
		if status == "in_room" or _gen != gen_before:
			return
	_reset()
	_set_status("offline", "")
	failed.emit("lost", message_for("lost"))


func _set_status(s: String, detail: String) -> void:
	status = s
	status_changed.emit(s, detail)


# ---------------------------------------------------------------- sending and receiving

func _send(m: Dictionary) -> void:
	if transport == "ws" and _ws != null:
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_ws.send_text(JSON.stringify(m))
	elif transport == "poll":
		_out.append(m)
		_pump_tx()


func _process(delta: float) -> void:
	if transport == "ws" and _ws != null:
		_ws.poll()
		while _ws != null and _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet()
			if _ws.was_string_packet():
				_receive(pkt.get_string_from_utf8())
		if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED and status in ["in_room", "joining"]:
			_ws = null
			transport = ""
			_drop()
			return
	if status == "in_room":
		_ping_t += delta
		if _ping_t >= PING_EVERY:
			_ping_t = 0.0
			if transport == "ws":
				_send({"t": "ping"})
	if transport == "poll" and _sid != "" and not _rx_busy and status in ["in_room", "joining", "reconnecting"]:
		_poll_rx()


func _receive(text: String) -> void:
	var m: Variant = JSON.parse_string(text)
	if typeof(m) == TYPE_DICTIONARY:
		_on_message(m)


func _on_message(m: Dictionary) -> void:
	match str(m.get("t", "")):
		"welcome":
			my_id = str(m.get("id", ""))
		"joined":
			room = str(m.get("room", ""))
			my_id = str(m.get("id", my_id))
			var fresh := {}
			for p in m.get("peers", []):
				if typeof(p) == TYPE_DICTIONARY:
					fresh[str(p.get("id", ""))] = _peer(p)
			for id in peers.keys():
				if not fresh.has(id):
					peer_left.emit(id)
			peers = fresh
			_make_room = false
			_set_status("in_room", "")
			joined.emit(room, peers.values())
			if not my_state.is_empty():
				_send({"t": "state", "s": my_state})
		"peer_join":
			var p := _peer(m)
			peers[p["id"]] = p
			peer_joined.emit(p)
		"peer_leave":
			var id := str(m.get("id", ""))
			if peers.erase(id):
				peer_left.emit(id)
		"peer_state":
			var id := str(m.get("id", ""))
			if peers.has(id):
				var s: Variant = m.get("s", {})
				peers[id]["state"] = s if typeof(s) == TYPE_DICTIONARY else {}
				peer_state.emit(id, peers[id]["state"])
		"say":
			var d: Variant = m.get("d", {})
			if typeof(d) == TYPE_DICTIONARY:
				var layer: Variant = get_meta("layer") if has_meta("layer") else null
				if answer_away and str((d as Dictionary).get("k", "")) == "vs_ask" and not (is_instance_valid(layer) and (layer as Node).is_inside_tree()):
					# no map on screen (a battle, the title, a menu screen): answer at once, so the friend isn't left waiting
					say({"k": "vs_no", "why": "away"}, str(m.get("from", "")))
				said.emit(str(m.get("from", "")), d)
		"error":
			var code := str(m.get("code", "error"))
			if status in ["joining", "reconnecting"]:
				var was_reconnect := status == "reconnecting"
				_gen += 1
				_reset()
				_set_status("offline", "")
				failed.emit("lost" if was_reconnect else code, message_for("lost" if was_reconnect else code))
			else:
				push_warning("Online: server said %s" % code)


func _peer(p: Dictionary) -> Dictionary:
	var s: Variant = p.get("state", {})
	return {"id": str(p.get("id", "")), "name": str(p.get("name", "Trainer")), "state": s if typeof(s) == TYPE_DICTIONARY else {}}


# ---------------------------------------------------------------- polling (when WebSockets are blocked)

func _pump_tx() -> void:
	if _tx_busy or _out.is_empty() or _tx == null:
		return
	var batch := _out.slice(0, 50)
	_out = _out.slice(50)
	var body := {"msgs": batch, "wait": 0}
	if _sid != "":
		body["sid"] = _sid
	_tx_busy = true
	var gen := _gen
	var err := _tx.request(server + "/poll", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		_tx_busy = false
		_out = batch + _out
		return
	var r: Array = await _tx.request_completed
	if gen != _gen:
		return
	_tx_busy = false
	if not _poll_answer(r):
		if transport == "poll" and gen == _gen:
			_out = batch + _out   # try again shortly
			await get_tree().create_timer(1.0, true, false, true).timeout
			if gen == _gen:
				_pump_tx()
		return
	_pump_tx()


func _poll_rx() -> void:
	_rx_busy = true
	var gen := _gen
	var err := _rx.request(server + "/poll", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify({"sid": _sid}))
	if err != OK:
		_rx_busy = false
		return
	var r: Array = await _rx.request_completed
	if gen != _gen:
		return
	_rx_busy = false
	_poll_answer(r)


## Handles one /poll answer. False when it failed (and the connection may be gone).
func _poll_answer(r: Array) -> bool:
	var code := int(r[1])
	if int(r[0]) != HTTPRequest.RESULT_SUCCESS or code != 200:
		_http_fail += 1
		if code == 410 or _http_fail >= 3:
			_sid = ""
			transport = ""
			_drop()
		return false
	_http_fail = 0
	var data: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if _sid == "":
		_sid = str(data.get("sid", ""))
	for m in data.get("msgs", []):
		if typeof(m) == TYPE_DICTIONARY:
			_on_message(m)
	return true


## Fire-and-forget request (used when leaving, so the others see you go straight away).
func _post_now(body: Dictionary) -> void:
	var req := HTTPRequest.new()
	req.timeout = 5.0
	add_child(req)
	req.request_completed.connect(func(_a, _b, _c, _d): req.queue_free())
	if req.request(server + "/poll", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		req.queue_free()
