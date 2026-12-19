extends SceneTree
## Online play: two (or more) games talk through the real room server, including over a pretend strict network.
## Needs Node.js. Starts the server and the pretend networks itself, then checks:
##   - home wifi (WebSocket) and college wifi that blocks WebSockets (plain HTTPS polling) share one room
##   - names, positions and steps pass both ways, quickly
##   - a wrong room code gives a clear message
##   - a sleeping free server (Render) is woken up and joined
##   - a wifi hiccup reconnects to the same room by itself
##   - leaving shows up for the friend straight away
## Run:  "$G" --headless --path . -s res://tests/online_test.gd      (exit code 1 on failure)

const PORT := 18080
const STRICT := 18081
const SLEEPY := 18082
const HICCUP := 18083

var _pass := 0
var _fail := 0
var _pids: Array[int] = []
var _node := "node"


func _init() -> void:
	_node = OS.get_environment("HUMANMON_NODE") if OS.get_environment("HUMANMON_NODE") != "" else "node"
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok:
		_pass += 1
		print("  ok    ", what)
	else:
		_fail += 1
		print("  FAIL  ", what)


func _spawn(args: Array) -> int:
	var dir := ProjectSettings.globalize_path("res://tools/online_server")
	var full: Array = []
	for a in args:
		full.append(str(a).replace("$DIR", dir))
	var pid := OS.create_process(_node, full)
	if pid > 0:
		_pids.append(pid)
	return pid


func _wait(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await process_frame
		t += 1.0 / 60.0 if Engine.get_frames_per_second() <= 0 else 1.0 / maxf(1.0, Engine.get_frames_per_second())
	return cond.call()


func _sleep(seconds: float) -> void:
	await create_timer(seconds).timeout


func _client(url: String, name_: String) -> OnlineClient:
	var c := OnlineClient.new()
	c.name = name_
	c.server = url
	root.add_child(c)
	return c


func _record(c: OnlineClient) -> Dictionary:
	var log := {"said": [], "left": [], "joined_peers": [], "states": [], "failed": [], "statuses": []}
	c.said.connect(func(from, d): log["said"].append([from, d, Time.get_ticks_msec()]))
	c.peer_left.connect(func(id): log["left"].append(id))
	c.peer_joined.connect(func(p): log["joined_peers"].append(p))
	c.peer_state.connect(func(id, s): log["states"].append([id, s]))
	c.failed.connect(func(code, _t): log["failed"].append(code))
	c.status_changed.connect(func(s, _d): log["statuses"].append(s))
	return log


func _run() -> void:
	print("Online play test")
	var out: Array = []
	if OS.execute(_node, ["--version"], out) != 0:
		_check(false, "Node.js runs (set HUMANMON_NODE if it is not on PATH)")
		_finish()
		return
	_spawn_server()
	_spawn(["$DIR/test/strict_network.js", STRICT, PORT, "--no-upgrade"])
	_spawn(["$DIR/test/strict_network.js", SLEEPY, PORT, "--sleep=6"])
	await _sleep(1.5)
	var home_url := "http://127.0.0.1:%d" % PORT
	var college_url := "http://127.0.0.1:%d" % STRICT

	# 1. home wifi hosts, college wifi (no WebSockets) joins
	var home := _client(home_url, "Home")
	var college := _client(college_url, "College")
	var hl := _record(home)
	var cl := _record(college)
	home.host("Adi", {"map": "hopewell_town", "cell": [8, 19], "facing": "down"})
	_check(await _wait(func(): return home.in_room(), 15.0), "home wifi hosts a room")
	_check(home.transport == "ws", "home wifi uses a WebSocket")
	_check(home.room.length() == 4, "room code has 4 letters (%s)" % home.room)
	college.join(home.room.to_lower(), "Friend", {"map": "lab", "cell": [5, 6], "facing": "up"})
	_check(await _wait(func(): return college.in_room(), 20.0), "college wifi joins with the code")
	_check(college.transport == "poll", "college wifi falls back to plain HTTPS (got %s)" % college.transport)
	_check(await _wait(func(): return home.peers.size() == 1, 5.0), "home sees the friend arrive")
	var friend_id: String = home.peers.keys()[0] if home.peers.size() == 1 else ""
	_check(friend_id != "" and home.peers[friend_id]["name"] == "Friend", "home sees the friend's name")
	_check(college.peers.size() == 1 and (college.peers.values()[0] as Dictionary)["name"] == "Adi", "college sees the host's name")
	_check(await _wait(func(): return home.peers.has(friend_id) and str(home.peers[friend_id]["state"].get("map", "")) == "lab", 5.0), "home knows which map the friend is on")
	# steps both ways
	home.set_state({"map": "lab", "cell": [4, 6], "facing": "right"})
	_check(await _wait(func(): return college.peers.size() == 1 and str((college.peers.values()[0] as Dictionary)["state"].get("map", "")) == "lab", 5.0), "college sees home walk into the same map")
	var sent_at := Time.get_ticks_msec()
	home.say({"k": "step", "m": "lab", "f": [4, 6], "c": [5, 6], "dir": "right", "n": 16})
	_check(await _wait(func(): return not cl["said"].is_empty(), 5.0), "a home step reaches college wifi")
	if not cl["said"].is_empty():
		var lag: int = int(cl["said"][0][2]) - sent_at
		_check(lag < 1500, "...within 1.5 s over plain HTTPS (%d ms)" % lag)
		var tile: Array = cl["said"][0][1]["c"]
		_check(int(tile[0]) == 5 and int(tile[1]) == 6, "...with the right tile")
	college.say({"k": "step", "m": "lab", "f": [5, 6], "c": [5, 5], "dir": "up", "n": 8})
	_check(await _wait(func(): return not hl["said"].is_empty(), 5.0), "a college step reaches home")
	# a burst of running steps keeps its order
	for i in 10:
		college.say({"k": "step", "i": i})
	_check(await _wait(func(): return hl["said"].size() >= 11, 5.0), "10 quick steps all arrive")
	var order_ok := true
	for i in range(1, mini(11, hl["said"].size())):
		if int(hl["said"][i][1].get("i", -1)) != i - 1:
			order_ok = false
	_check(order_ok, "...in order")

	# 2. a wrong code
	var lost := _client(home_url, "Lost")
	var ll := _record(lost)
	lost.join("QQQQ", "Lost", {})
	_check(await _wait(func(): return not ll["failed"].is_empty(), 10.0) and ll["failed"][0] == "no_room", "a wrong code says there is no such room")
	lost.queue_free()

	# 3. a sleeping server is woken up
	var sleepy := _client("http://127.0.0.1:%d" % SLEEPY, "Sleepy")
	var sl := _record(sleepy)
	sleepy.host("Early", {"map": "route1"})
	_check(await _wait(func(): return sleepy.in_room(), 40.0), "a sleeping server is woken and joined")
	_check(sl["statuses"].has("waking"), "...after showing 'waking up'")
	sleepy.leave()
	sleepy.queue_free()

	# 4. a wifi hiccup: the connection drops and comes back to the same room
	_spawn(["$DIR/test/strict_network.js", HICCUP, PORT, "--cut-after=4"])
	await _sleep(0.8)
	var shaky := _client("http://127.0.0.1:%d" % HICCUP, "Shaky")
	var shl := _record(shaky)
	shaky.join(home.room, "Shaky", {"map": "lab"})
	_check(await _wait(func(): return shaky.in_room(), 10.0), "a third player joins (up to 4)")
	var room_before := shaky.room
	var joins_before: int = hl["joined_peers"].size()
	_check(await _wait(func(): return shl["statuses"].has("reconnecting"), 12.0), "the hiccup is noticed")
	_check(await _wait(func(): return shaky.in_room() and shaky.room == room_before, 30.0), "...and the game reconnects to the same room by itself")
	_check(await _wait(func(): return hl["joined_peers"].size() > joins_before, 10.0), "...and the others see it come back")
	shaky.leave()

	# 5. leaving
	var left_before: int = hl["left"].size()
	college.leave()
	_check(await _wait(func(): return hl["left"].size() > left_before + 0 and home.peers.size() <= 1, 6.0), "home sees the friend leave")
	_check(college.status == "offline" and college.room == "", "the friend is offline after leaving")
	home.leave()
	_finish()


func _spawn_server() -> void:
	# OS.create_process passes no extra environment, so the port goes in as an argument
	var dir := ProjectSettings.globalize_path("res://tools/online_server")
	var pid := OS.create_process(_node, ["-e", "const s=require(process.argv[1]).createServer();s.listen(%d,'127.0.0.1')" % PORT, dir + "/server.js"])
	if pid > 0:
		_pids.append(pid)


func _finish() -> void:
	for p in _pids:
		OS.kill(p)
	print("")
	print("online: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
