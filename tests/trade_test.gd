extends SceneTree
## Trading heroes with a friend online (scripts/game/trade.gd, scripts/net/trade_screen.gd, the TRADE request).
##   1. The swap itself: same team or PC spot, level, XP and moves come along, full HP, no duplicates, never empty.
##   2. A whole trade between this game and a friend over the real room server: request, YES, both pick, both
##      confirm, the save changes and is saved.
##   3. Changing a pick takes CONFIRM back; cancel, the friend cancelling and the friend leaving trade nothing;
##      a hero the friend already has can't be offered.
## Needs Node.js. Run:  "$G" --headless --path . -s res://tests/trade_test.gd      (exit code 1 on failure)

const PORT := 18095

var _pass := 0
var _fail := 0
var _pids: Array[int] = []
var content: ContentDB
var main: Node


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if ok:
		_pass += 1
		print("  ok    ", what)
	else:
		_fail += 1
		print("  FAIL  ", what)


func wait_for(cond: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _story() -> Dictionary:
	var s := Story.new_story("Adi")
	for f in ["intro_done", "start_thought"]:
		Story.set_flag(s, f)
	Story.give_starter(s, "thor")
	Story.add_caught(s, "goku", 14, 10)
	return s


func _run() -> void:
	print("Trade test")
	content = ContentDB.load_default()
	_part_swap()
	await _part_online()
	_finish()


# ------------------------------------------------------------------ 1

func _part_swap() -> void:
	var s := _story()
	var party_before: Array = (s["party"] as Array).duplicate()
	var rec := Trade.clean_record(content, {"id": "iron_man", "lv": 22, "xp": 345, "mv": Array(Progression.moveset_of({"humanmons": {"iron_man": {"level": 22}}}, content, "iron_man"))})
	check(not rec.is_empty() and rec["lv"] == 22, "a hero from the network is checked and kept with its level")
	check(Trade.apply(s, "goku", rec) == "", "Goku for Iron Man works")
	check(s["party"] == [party_before[0], "iron_man"], "Iron Man takes Goku's team slot (%s)" % [s["party"]])
	check(not (s["humanmons"] as Dictionary).has("goku") and int(s["humanmons"]["iron_man"]["level"]) == 22 and int(s["humanmons"]["iron_man"]["xp"]) == 345, "Goku is gone; Iron Man arrives at level 22 with his XP")
	check((s["humanmons"]["iron_man"] as Dictionary).get("moves") == rec["mv"], "...and his four moves")
	check(not (s.get("hp", {}) as Dictionary).has("iron_man") and (s["caught"] as Array).has("iron_man"), "...at full HP, and counted as yours in the Dex")
	check(Trade.apply(s, "thor", rec) != "" and (s["party"] as Array).has("thor"), "you can't get a hero you already have (nothing changes)")
	check(Trade.apply(s, "batman", Trade.clean_record(content, {"id": "spider_man", "lv": 5})) != "", "you can't give a hero you don't have")
	check(Trade.clean_record(content, {"id": "not_a_hero"}).is_empty() and Trade.clean_record(content, {"id": "goku", "lv": 999})["lv"] == Progression.MAX_LEVEL, "fake heroes are refused, levels capped")
	# a PC hero swaps into its PC slot
	var p := _story()
	for id in ["iron_man", "captain_america", "spider_man", "batman", "naruto"]:
		Story.add_caught(p, id, 5, 10)
	check((p["party"] as Array).size() == 6 and (p["box"] as Array).has("naruto"), "a full team puts the 7th hero in the PC")
	var at := Story.box_address(Story.box_layout(p), "naruto")
	check(Trade.apply(p, "naruto", Trade.clean_record(content, {"id": "kratos", "lv": 30})) == "", "a PC hero can be traded")
	check(Story.box_address(Story.box_layout(p), "kratos") == at and (p["party"] as Array).size() == 6 and not (p["box"] as Array).has("naruto"), "...and the new hero takes its PC slot (team still 6)")
	# one hero only: you still have one after the trade
	var one := Story.new_story("Solo")
	Story.give_starter(one, "thor")
	check(Trade.apply(one, "thor", Trade.clean_record(content, {"id": "goku", "lv": 5})) == "" and one["party"] == ["goku"], "trading your only hero leaves you the new one (never an empty team)")
	var lst := Trade.offer_list(_story(), ["goku"])
	check(lst.size() == 2 and not bool(lst.filter(func(o): return o["id"] == "goku")[0]["ok"]), "a hero your friend already has is greyed out")


# ------------------------------------------------------------------ 2 and 3

func _start_server() -> bool:
	var node := OS.get_environment("HUMANMON_NODE") if OS.get_environment("HUMANMON_NODE") != "" else "node"
	var out: Array = []
	if OS.execute(node, ["--version"], out) != 0:
		check(false, "Node.js runs")
		return false
	var dir := ProjectSettings.globalize_path("res://tools/online_server")
	var pid := OS.create_process(node, ["-e", "const s=require(process.argv[1]).createServer();s.listen(%d,'127.0.0.1')" % PORT, dir + "/server.js"])
	if pid > 0:
		_pids.append(pid)
	await create_timer(1.2).timeout
	return pid > 0


func _box() -> Node:
	return main.get("current").get_node_or_null("OnlineChoice")


func _trade() -> TradeScreen:
	return main.get("current").get_node_or_null("TradeScreen") as TradeScreen


func _press_box(label: String) -> void:
	var b := _box()
	if b != null:
		for c in b.get_children():
			if c is Button and (c as Button).text == label:
				(c as Button).pressed.emit()


## The friend asks for a trade and this game says YES: both trade screens open.
func _open_trade(friend: OnlineClient, heard: Array, seed: int, friend_owned: Array) -> bool:
	heard.clear()
	friend.say({"k": "vs_ask", "kind": "trade", "v": VersusBattle.VERSION, "cv": VersusBattle.content_version(content), "spec": {}, "own": friend_owned, "seed": seed}, OnlineClient.shared().my_id)
	if not await wait_for(func(): return _box() != null, 5.0):
		return false
	_press_box("YES")
	if not await wait_for(func(): return heard.any(func(d): return str(d.get("k", "")) == "vs_yes"), 5.0):
		return false
	friend.say({"k": "vs_go", "seed": seed}, OnlineClient.shared().my_id)
	return await wait_for(func(): return _trade() != null, 5.0)


func _part_online() -> void:
	if not await _start_server():
		return
	main = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", "user://trade_check_%d.json" % OS.get_process_id())
	main.set("wild_spawns", false)
	root.add_child(main)
	var story := _story()
	main.get("progress")["story"] = story
	main.call("show_overworld")
	await create_timer(0.5).timeout
	var net := OnlineClient.shared()
	await process_frame
	net.server = "http://127.0.0.1:%d" % PORT
	var friend := OnlineClient.new()
	friend.server = net.server
	root.add_child(friend)
	friend.host("Riya", {"map": "hopewell_town", "cell": [1, 1]})
	await wait_for(func(): return friend.in_room(), 15.0)
	var layer: Node = main.get("current").get_node_or_null("OnlineLayer")
	net.join(friend.room, "Adi", layer.call("my_state"))
	await wait_for(func(): return net.in_room() and friend.peers.size() == 1, 15.0)
	var heard: Array = []
	friend.said.connect(func(_f, d): heard.append(d))
	var iron := {"id": "iron_man", "lv": 18, "xp": 77, "mv": Array(Progression.moveset_of({"humanmons": {"iron_man": {"level": 18}}}, content, "iron_man"))}

	# a whole trade
	check(await _open_trade(friend, heard, 11, ["iron_man", "thor"]), "a trade request: YES opens the TRADE screen")
	var ts := _trade()
	if ts == null:
		return
	var thor_btn := ts.find_child("Give_thor", true, false) as Button
	check(thor_btn != null and thor_btn.disabled, "Thor is greyed out (your friend already has Thor)")
	check(ts._confirm.disabled, "CONFIRM waits until both picked")
	ts.pick("goku")
	check(await wait_for(func(): return heard.any(func(d): return str(d.get("k", "")) == "tr_pick" and str((d.get("rec", {}) as Dictionary).get("id", "")) == "goku"), 5.0), "your pick reaches the friend, with its level")
	friend.say({"k": "tr_pick", "rec": iron}, net.my_id)
	check(await wait_for(func(): return not ts.theirs.is_empty(), 5.0) and ts._their_label.text.contains("Iron Man"), "the friend's offer shows on your screen")
	ts.confirm()
	check(ts.my_ok and story["party"].has("goku"), "you confirm: nothing swaps until your friend confirms too")
	# the friend changes their mind: your CONFIRM is taken back
	heard.clear()
	var spider := {"id": "spider_man", "lv": 9, "xp": 0}
	friend.say({"k": "tr_pick", "rec": spider}, net.my_id)
	check(await wait_for(func(): return not ts.my_ok and str(ts.theirs.get("id", "")) == "spider_man", 5.0), "the friend changes their offer: your CONFIRM is taken back")
	check(await wait_for(func(): return heard.any(func(d): return str(d.get("k", "")) == "tr_unok"), 5.0), "...and the friend is told")
	# an old CONFIRM (for Iron Man) from the friend does nothing
	friend.say({"k": "tr_ok", "give": "iron_man", "get": "goku"}, net.my_id)
	await create_timer(0.3).timeout
	ts.confirm()
	await create_timer(0.3).timeout
	check(story["party"].has("goku") and not ts.finished, "a CONFIRM for the old offer swaps nothing")
	friend.say({"k": "tr_ok", "give": "spider_man", "get": "goku"}, net.my_id)
	check(await wait_for(func(): return ts.finished, 5.0), "both confirm the same two heroes: the trade happens")
	check(story["party"] == ["thor", "spider_man"] and not (story["humanmons"] as Dictionary).has("goku") and int(story["humanmons"]["spider_man"]["level"]) == 9, "Spider-Man took Goku's spot in your team")
	var saved := SaveGame.load_file(str(main.get("save_path")), content, StorySlots.valid_profile_payload.bind(content))
	var saved_story: Dictionary = (saved.get("progress", {}) as Dictionary).get("story", {})
	check((saved_story.get("party", []) as Array).has("spider_man"), "...and it's saved")
	ts.call("_close")
	await create_timer(0.3).timeout
	check(not bool(main.get("current").get("busy")), "closing the trade screen lets you walk again")

	# you cancel: nothing traded, the friend is told
	var before := var_to_str([story["party"], story["humanmons"]])
	check(await _open_trade(friend, heard, 12, []), "a second trade request comes through")
	ts = _trade()
	heard.clear()
	ts.pick("thor")
	friend.say({"k": "tr_pick", "rec": iron}, net.my_id)
	await wait_for(func(): return not ts.theirs.is_empty(), 5.0)
	ts.cancel()
	check(await wait_for(func(): return heard.any(func(d): return str(d.get("k", "")) == "tr_quit"), 5.0) and var_to_str([story["party"], story["humanmons"]]) == before, "CANCEL trades nothing and tells the friend")
	ts.call("_close")
	await create_timer(0.3).timeout

	# the friend cancels
	check(await _open_trade(friend, heard, 13, []), "a third trade request comes through")
	ts = _trade()
	ts.pick("thor")
	ts.confirm()
	friend.say({"k": "tr_quit"}, net.my_id)
	check(await wait_for(func(): return ts.finished, 5.0) and var_to_str([story["party"], story["humanmons"]]) == before, "the friend cancelling trades nothing")
	ts.call("_close")
	await create_timer(0.3).timeout

	# the friend leaves mid-trade
	check(await _open_trade(friend, heard, 14, []), "a fourth trade request comes through")
	ts = _trade()
	ts.pick("thor")
	friend.say({"k": "tr_pick", "rec": iron}, net.my_id)
	await wait_for(func(): return not ts.theirs.is_empty(), 5.0)
	ts.confirm()
	friend.leave()
	check(await wait_for(func(): return ts.finished, 10.0) and var_to_str([story["party"], story["humanmons"]]) == before, "the friend leaving mid-trade trades nothing")
	ts.call("_close")
	await create_timer(0.3).timeout
	net.leave()


func _finish() -> void:
	for p in _pids:
		OS.kill(p)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://trade_check_%d.json" % OS.get_process_id()))
	print("")
	print("trade: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
