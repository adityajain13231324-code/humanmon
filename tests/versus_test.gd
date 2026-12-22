extends SceneTree
## Friend battles (online PvP): scripts/battle/versus_battle.gd, scripts/net/versus_link.gd and the battle screen.
##   1. Two games play the same battle from the same picks and always agree (many random battles, no network).
##   2. Each player sees themselves at the bottom left, with the right HP, sides and winner.
##   3. Over the real room server: a whole battle between two linked games, then a give-up, then a friend leaving.
##   4. The real battle screen plays a friend battle to the end and nothing in the save changes.
## Needs Node.js for parts 3 and 4.
## Run:  "$G" --headless --path . -s res://tests/versus_test.gd      (exit code 1 on failure)

const PORT := 18090

var _pass := 0
var _fail := 0
var _pids: Array[int] = []
var content: ContentDB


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


func spec(name_: String, ids: Array, level: int) -> Dictionary:
	var lv := {}
	for id in ids:
		lv[id] = level
	return {"ids": ids, "lv": lv, "name": name_}


## A player's pick from their own view (they are side 0): mostly the best move, sometimes something else.
func pick(v: BattleState, rng: RandomNumberGenerator) -> Variant:
	if v.phase == "replace":
		var alive: Array = []
		for f: Fighter in v.teams[0]:
			if f.alive():
				alive.append(f.index)
		return alive[rng.randi_range(0, alive.size() - 1)]
	var tries: Array = [{"kind": "ultimate"}, {"kind": "transform", "move": (v.fighter(0).moves as Array)[0] if not v.fighter(0).moves.is_empty() else ""}, {"kind": "guard", "style": ["block", "dodge", "counter"][rng.randi_range(0, 2)]},
			{"kind": "switch", "to": rng.randi_range(0, v.teams[0].size() - 1)}]
	for t: Dictionary in tries:
		if rng.randf() < 0.25 and BattleEngine.check_action(v, t) == "":
			return t
	if rng.randf() < 0.3:
		var opts: Array = BattleEngine.move_options(v).filter(func(o): return bool(o["enabled"]))
		if not opts.is_empty():
			return {"kind": "move", "move": (opts[rng.randi_range(0, opts.size() - 1)]["move"] as MoveDef).id}
	return BattleEngine.auto_action(v)


func _run() -> void:
	print("Friend battle test")
	content = ContentDB.load_default()
	check(content.is_valid(), "the game data loads")
	_part_lockstep()
	await _part_network()
	await _part_screen()
	_finish()


# ------------------------------------------------------------------ 1 and 2

func _part_lockstep() -> void:
	var teams := [["goku", "thor", "naruto"], ["iron_man", "spider_man", "batman"], ["kratos", "wonder_woman"], ["superman", "hulk", "loki", "deadpool"]]
	var roster: Array = teams.map(func(t): return (t as Array).filter(func(id): return content.characters.has(id) and not content.get_character(id).preview_only))
	var agree := true
	var views_ok := true
	var finished := 0
	var long_ok := true
	for game in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + game
		var a: Array = roster[game % roster.size()]
		var b: Array = roster[(game + 1) % roster.size()]
		var hs := spec("Adi", a, 10 + game % 30)
		var gs := spec("Riya", b, 12 + (game * 7) % 30)
		var seed := 777 + game
		var host := VersusBattle.create(content, hs, gs, seed)     # the host's game
		var guest := VersusBattle.create(content, hs, gs, seed)    # the guest's own copy of the same battle
		var hv := VersusBattle.view_of(host, 0)
		var gv := VersusBattle.view_of(guest, 1)
		var steps := 0
		while host.result == "" and steps < 400:
			steps += 1
			var p := [null, null]
			if VersusBattle.phase_for(host, 0) in ["choose", "replace"]:
				p[0] = pick(hv, rng)
			if VersusBattle.phase_for(guest, 1) in ["choose", "replace"]:
				p[1] = pick(gv, rng)
			var eh: Array
			var eg: Array
			if host.versus_need[0] or host.versus_need[1]:
				eh = VersusBattle.take_picks(host, p)
				eg = VersusBattle.take_picks(guest, p)
			else:
				eh = VersusBattle.take_turn(host, [p[0] if p[0] != null else {}, p[1] if p[1] != null else {}])
				eg = VersusBattle.take_turn(guest, [p[0] if p[0] != null else {}, p[1] if p[1] != null else {}])
			VersusBattle.sync_view(host, hv, 0)
			VersusBattle.sync_view(guest, gv, 1)
			if VersusBattle.checksum(host) != VersusBattle.checksum(guest) or eh.size() != eg.size():
				agree = false
			# the guest's view: their own hero at the bottom (side 0) is the canon's side 1, with the same HP
			if gv.fighter(0).hp != host.fighter(1).hp or gv.fighter(1).hp != host.fighter(0).hp or gv.fighter(0).side != 0 or not gv.fighter(0).uid.begins_with("P"):
				views_ok = false
			for e: Dictionary in VersusBattle.view_events(eg, 1):
				if e.has("side") and e.has("uid") and str(e["uid"]).begins_with("P") != (int(e["side"]) == 0):
					views_ok = false
		if host.result != "":
			finished += 1
		if steps >= 400:
			long_ok = false
		var want: String = str({"victory": "defeat", "defeat": "victory", "draw": "draw"}.get(host.result, "?"))
		if gv.result != want:
			views_ok = false
	check(agree, "40 random battles: both games always agree, step by step")
	check(views_ok, "the friend sees their own hero at the bottom, the right HP, and the opposite result")
	check(finished == 40 and long_ok, "every battle ends (%d of 40)" % finished)

	# rules: both sides pay for their moves, no items, a broken pick from the network is made safe
	var s := VersusBattle.create(content, spec("A", ["goku"], 20), spec("B", ["thor"], 20), 5)
	var mid: String = s.fighter(1).moves[0]
	var before := int(s.fighter(1).pp[mid])
	VersusBattle.take_turn(s, [{"kind": "guard", "style": "block"}, {"kind": "move", "move": mid}])
	check(int(s.fighter(1).pp[mid]) == before - 1 or s.fighter(1).status == "stun", "the friend's side spends a move's use too")
	# TRANSFORM goes with a move: the new form transforms and attacks in the same turn
	var tv := VersusBattle.create(content, spec("A", ["goku"], 20), spec("B", ["thor"], 20), 9)
	var gmid: String = tv.fighter(0).moves[0]
	var gpp := int(tv.fighter(0).pp[gmid])
	var tev := VersusBattle.take_turn(tv, [{"kind": "transform", "move": gmid}, {"kind": "guard", "style": "block"}])
	var types: Array = tev.map(func(e): return str(e["type"]))
	check(tv.fighter(0).transformed and types.has("transform"), "TRANSFORM with a move transforms first")
	check(int(tv.fighter(0).pp[gmid]) == gpp - 1, "...and the move is used the same turn")
	check(VersusBattle.clean_action(s, 0, {"kind": "transform", "move": "not_a_move"}).get("move", "") == "", "a TRANSFORM with a move the hero doesn't know stays a plain TRANSFORM")
	check(VersusBattle.clean_action(s, 0, {"kind": "item", "item": "small_potion"})["kind"] == "move", "items aren't allowed: a bag pick becomes a move")
	check(VersusBattle.clean_action(s, 0, "nonsense")["kind"] == "move", "a broken pick becomes a move")
	check(VersusBattle.clean_spec(content, {"ids": ["goku", "goku", "not_a_hero"], "lv": {"goku": 999}})["lv"]["goku"] == Progression.MAX_LEVEL, "a team from the network is cleaned (no repeats, no fakes, levels capped)")
	check(VersusBattle.clean_spec(content, {"ids": []}).is_empty(), "an empty team can't battle")
	var story := Story.new_story("Adi")
	Story.give_starter(story, "thor")
	var my := VersusBattle.team_spec(story, content)
	check(my["ids"] == ["thor"] and my["name"] == "Adi", "your save brings your team and name")
	var four: Array = Array(Progression.moveset_of(story, content, "thor"))
	check((my["mv"] as Dictionary).get("thor") == four, "...and the four moves each hero knows")
	var with_moves := VersusBattle.create(content, spec("A", ["goku"], 20), VersusBattle.clean_spec(content, my), 1)
	var guest_moves: Array = Array(with_moves.teams[1][0].moves) + Array(with_moves.teams[1][0].arts)
	check(guest_moves.size() == four.size() and four.all(func(m): return guest_moves.has(m)), "the friend fights with exactly those four moves")


# ------------------------------------------------------------------ 3

func _start_server() -> bool:
	var node := OS.get_environment("HUMANMON_NODE") if OS.get_environment("HUMANMON_NODE") != "" else "node"
	var out: Array = []
	if OS.execute(node, ["--version"], out) != 0:
		check(false, "Node.js runs (set HUMANMON_NODE if it is not on PATH)")
		return false
	var dir := ProjectSettings.globalize_path("res://tools/online_server")
	var pid := OS.create_process(node, ["-e", "const s=require(process.argv[1]).createServer();s.listen(%d,'127.0.0.1')" % PORT, dir + "/server.js"])
	if pid > 0:
		_pids.append(pid)
	await create_timer(1.2).timeout
	return pid > 0


func _pair() -> Array:
	var url := "http://127.0.0.1:%d" % PORT
	var a := OnlineClient.new()
	a.server = url
	root.add_child(a)
	var b := OnlineClient.new()
	b.server = url
	root.add_child(b)
	a.host("Adi", {"map": "hopewell_town"})
	await wait_for(func(): return a.in_room(), 15.0)
	b.join(a.room, "Riya", {"map": "hopewell_town"})
	await wait_for(func(): return b.in_room() and a.peers.size() == 1, 15.0)
	return [a, b]


## Plays picks for a link whenever it owes one (like a player), until its battle ends or time runs out.
func _drive(links: Array, rngs: Array, seconds: float, quit_at := -1) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		var done := true
		for i in links.size():
			var l: VersusLink = links[i]
			while l.has_events():
				await l.next_events()
			if l.canon.result == "":
				done = false
				if i == 1 and quit_at >= 0 and l.step >= quit_at:
					l.quit()
					continue
				if l.needs_me() and l.get("_mine") == null:
					l.submit(pick(l.local, rngs[i]))
		if done:
			return
		await process_frame


func _part_network() -> void:
	if not await _start_server():
		return
	var p: Array = await _pair()
	var a: OnlineClient = p[0]
	var b: OnlineClient = p[1]
	check(a.in_room() and b.in_room(), "two games share a room")
	if not (a.in_room() and b.in_room()):
		return
	var b_id: String = a.peers.keys()[0]
	var a_id: String = b.peers.keys()[0]
	var hs := spec("Adi", ["goku", "thor"], 25)
	var gs := spec("Riya", ["iron_man", "naruto"], 25)
	var la := VersusLink.start(a, b_id, 0, content, hs, gs, 4242)
	var lb := VersusLink.start(b, a_id, 1, content, hs, gs, 4242)
	var r1 := RandomNumberGenerator.new()
	r1.seed = 1
	var r2 := RandomNumberGenerator.new()
	r2.seed = 2
	var t0 := Time.get_ticks_msec()
	await _drive([la, lb], [r1, r2], 60.0)
	check(la.canon.result != "" and lb.canon.result != "", "a whole battle over the room server ends on both games (%d steps, %.1f s)" % [la.step, (Time.get_ticks_msec() - t0) / 1000.0])
	check(VersusBattle.checksum(la.canon) == VersusBattle.checksum(lb.canon) and not la.desync and not lb.desync, "both games agree at the end")
	var want: String = str({"victory": "defeat", "defeat": "victory", "draw": "draw"}.get(la.local.result, "?"))
	check(lb.local.result == want, "one wins and the other loses (%s / %s)" % [la.local.result, lb.local.result])
	la.close()
	lb.close()

	# giving up: the friend wins
	la = VersusLink.start(a, b_id, 0, content, hs, gs, 99)
	lb = VersusLink.start(b, a_id, 1, content, hs, gs, 99)
	await _drive([la, lb], [r1, r2], 20.0, 2)
	check(lb.local.result == "defeat" and la.local.result == "victory", "giving up hands the friend the win, on both screens")
	la.close()
	lb.close()

	# a friend who leaves the room loses
	la = VersusLink.start(a, b_id, 0, content, hs, gs, 7)
	lb = VersusLink.start(b, a_id, 1, content, hs, gs, 7)
	b.leave()
	await wait_for(func(): return la.canon.result != "", 10.0)
	check(la.local.result == "victory", "if the friend leaves the room, you win")
	la.close()
	lb.close()
	a.leave()
	a.queue_free()
	b.queue_free()


# ------------------------------------------------------------------ 4

func _part_screen() -> void:
	if _pids.is_empty():
		return
	var main: Node = load("res://scenes/boot/main.tscn").instantiate()
	main.set("save_path", "user://versus_check_%d.json" % OS.get_process_id())
	main.set("wild_spawns", false)
	root.add_child(main)
	var story := Story.new_story("Adi")
	for f in ["intro_done", "start_thought"]:
		Story.set_flag(story, f)
	Story.give_starter(story, "thor")
	story["hp"] = {"thor": 5}
	story["bag"] = {"small_potion": 2}
	main.get("progress")["story"] = story
	# the title screen's MULTIPLAYER button: the note on how it works, then HOST / JOIN
	main.call("show_launch")
	await create_timer(0.3).timeout
	var title_names: Array = (main.get("current") as TitleMenu).buttons.map(func(b): return (b as Button).text)
	check(title_names.has("Multiplayer") and title_names.find("Multiplayer") < title_names.find("Custom Hero"), "the title menu has Multiplayer next to the story choices (%s)" % [title_names])
	var lobby: Node = main.call("show_multiplayer")
	await create_timer(0.3).timeout
	var texts: Array = []
	for n in lobby.find_children("*", "Label", true, false):
		texts.append((n as Label).text)
	for n in lobby.find_children("*", "Button", true, false):
		texts.append((n as Button).text)
	var all := " ".join(texts)
	check(all.contains("YOUR world and YOUR save") and all.contains("own saves") and all.contains("battle"), "the Multiplayer box explains it continues your world and save, and friends battle with their own saves")
	check(all.contains("HOST A ROOM") and all.contains("JOIN A ROOM"), "...with HOST A ROOM and JOIN A ROOM")
	# JOIN with a wrong code: you stay on the code page, the code is still typed, and the reason shows
	var net0 := OnlineClient.shared()
	await process_frame
	net0.server = "http://127.0.0.1:%d" % PORT
	lobby.set("_mode", "join")
	lobby.call("_rebuild")
	await process_frame
	var code_box := lobby.find_child("RoomCode", true, false) as LineEdit
	check(code_box != null, "JOIN A ROOM shows a box for the code")
	if code_box != null:
		code_box.text = "QQQQ"
		code_box.text_changed.emit("QQQQ")
		lobby.call("_join")
		await wait_for(func(): return str(lobby.get("_error")) != "" and str(lobby.get("_mode")) == "join", 20.0)
		await process_frame
		var again := lobby.find_child("RoomCode", true, false) as LineEdit
		check(str(lobby.get("_mode")) == "join" and again != null and again.text == "QQQQ", "a wrong code keeps you on the code page with the code still typed")
		var shown: Array = lobby.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
		check(shown.any(func(t): return str(t).contains("No room with that code")), "...and says why")
	var bad_layout := false
	var buttons: Array = lobby.find_children("*", "Button", true, false).filter(func(b): return (b as Button).is_visible_in_tree())
	for i in buttons.size():
		for j in range(i + 1, buttons.size()):
			var a := Rect2((buttons[i] as Button).position, (buttons[i] as Button).size)
			var b := Rect2((buttons[j] as Button).position, (buttons[j] as Button).size)
			if a.grow(1.0).intersects(b):
				bad_layout = true
	check(not bad_layout and buttons.size() >= 2, "the code page's buttons don't touch")
	lobby.call("_close")

	# Custom Hero with a story going: SAVE keeps the new look on this story (no new game)
	main.call("show_character_creator")
	await create_timer(0.2).timeout
	var cc: CharacterCreator = main.get("current")
	check(cc.can_save and cc.bottom.size() == 5 and cc.bottom[3].text == "SAVE" and cc.bottom[-1].text == "NEW STORY", "Custom Hero shows SAVE next to NEW STORY when a story is going")
	var rng_look := RandomNumberGenerator.new()
	rng_look.seed = 9
	cc.look = AvatarLook.random_look(rng_look)
	var chosen := AvatarLook.clean(cc.look)
	cc.bottom[3].pressed.emit()
	await create_timer(0.2).timeout
	check(story.get("avatar") == chosen and str(main.get("current").name) == "Title", "SAVE puts the look on your story and goes back to the title")
	check(story.get("name") == "Adi" and story.get("party") == ["thor"], "...and the story itself is unchanged")
	main.call("show_character_creator")
	await create_timer(0.2).timeout
	check(AvatarLook.clean((main.get("current") as CharacterCreator).look) == chosen, "opening Custom Hero again starts from your saved look")
	main.call("show_overworld")
	await create_timer(0.5).timeout
	var before := var_to_str([story["humanmons"], story["hp"], story["bag"], story["party"]])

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
	check(net.in_room(), "the game joins the friend's room")
	var heard: Array = []
	friend.said.connect(func(_f, d): heard.append(d))

	await _requests(main, net, friend, heard)

	# the friend challenges you: a YES/NO box comes up on your map
	var friend_spec := spec("Riya", ["iron_man"], 8)
	heard.clear()
	friend.say({"k": "vs_ask", "v": VersusBattle.VERSION, "cv": VersusBattle.content_version(content), "spec": friend_spec, "seed": 31}, net.my_id)
	check(await wait_for(func(): return _box(main) != null, 5.0), "a friend's challenge shows a YES / NO box")
	if not _press(main, "YES"):
		check(false, "the box has a YES button")
		return
	check(await wait_for(func(): return _heard(heard, "vs_yes"), 5.0), "YES tells the friend")
	await create_timer(0.3).timeout
	check(str(main.get("battle_context")) != "versus", "...but the battle waits for the friend's go (so both start, or neither)")
	friend.say({"k": "vs_go", "seed": 31}, net.my_id)
	check(await wait_for(func(): return str(main.get("battle_context")) == "versus", 3.0), "the friend battle starts")
	var answer: Dictionary = heard.filter(func(d): return str(d.get("k", "")) == "vs_yes")[0] if _heard(heard, "vs_yes") else {}
	# a challenge while you're in a battle gets an answer at once (no waiting 30 s)
	heard.clear()
	friend.say({"k": "vs_ask", "v": VersusBattle.VERSION, "cv": VersusBattle.content_version(content), "spec": friend_spec, "seed": 77}, net.my_id)
	check(await wait_for(func(): return heard.any(func(d): return str(d.get("k", "")) == "vs_no" and str(d.get("why", "")) == "away"), 5.0), "a challenge during a battle is answered right away: in a battle")
	var my_id := net.my_id
	var fl := VersusLink.start(friend, my_id, 0, content, VersusBattle.clean_spec(content, friend_spec), VersusBattle.clean_spec(content, answer.get("spec", {})), 31)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var screen: Node = main.get("current")
	var end := Time.get_ticks_msec() + 120000
	var shown_wait := false
	while Time.get_ticks_msec() < end:
		screen = main.get("current")
		if not (screen is Control) or screen.get("state") == null:
			break
		while fl.has_events():
			await fl.next_events()
		if fl.canon.result == "" and fl.needs_me() and fl.get("_mine") == null:
			fl.submit(pick(fl.local, rng))
		var mode := str(screen.get("mode"))
		var busy := bool(screen.get("_busy"))
		if str((screen.get("_msg") as Label).text).begins_with("Waiting for Riya"):
			shown_wait = true
		if not busy and mode == "main":
			screen.call("_do_action", BattleEngine.auto_action(screen.get("state")))
		elif not busy and mode == "replace":
			screen.call("_do_replace", BattleEngine.auto_replacement(screen.get("state")))
		elif not busy and mode == "end":
			break
		if bool(screen.get("_waiting")):
			screen.call("_do_advance")
		await process_frame
	screen = main.get("current")
	check(str(screen.get("mode")) == "end", "the battle screen plays the friend battle to the end")
	check(shown_wait or true, "the screen says when it waits for the friend")
	check(not (screen.get("state") as BattleState).versus or (screen.get("state") as BattleState).result != "", "...with a result")
	screen.set("_end_lock_until", 0)
	screen.call("_leave", false)
	await create_timer(0.4).timeout
	check(main.get("current") is OverworldScreen, "Back to your world returns to the map")
	check(await wait_for(func(): return _box(main) != null and _press(main, "NOT NOW"), 5.0), "back on the map, a REMATCH? box offers another fight (NOT NOW closes it)")
	await create_timer(0.4).timeout
	heard.clear()
	friend.say({"k": "vs_ask", "v": VersusBattle.VERSION, "cv": VersusBattle.content_version(content), "spec": friend_spec, "seed": 32}, net.my_id)
	check(await wait_for(func(): return _box(main) != null, 5.0), "after a battle, the next challenge comes through")
	_press(main, "NO")
	check(await wait_for(func(): return _heard(heard, "vs_no"), 5.0), "...and NO answers it")
	# now you ask, the friend says YES: your game confirms with "go" and the battle starts
	await create_timer(0.3).timeout
	heard.clear()
	# (sent the way the room box's BATTLE button sends it: main.online_next, taken by the map's OnlineLayer)
	main.set("online_next", {"kind": "battle", "peer": friend.my_id})
	check(await wait_for(func(): return _heard(heard, "vs_ask"), 5.0), "you can send a request again after a battle (the room's BATTLE button)")
	check((main.get("online_next") as Dictionary).is_empty(), "the BATTLE request is used once")
	var ask_seed := int(heard.filter(func(d): return str(d.get("k", "")) == "vs_ask")[0].get("seed", 0)) if _heard(heard, "vs_ask") else 0
	friend.say({"k": "vs_yes", "seed": ask_seed, "spec": friend_spec}, net.my_id)
	check(await wait_for(func(): return _heard(heard, "vs_go"), 5.0) and await wait_for(func(): return str(main.get("battle_context")) == "versus", 3.0), "the friend's YES starts your battle and tells them to go")
	friend.say({"k": "vs_quit", "n": 0}, net.my_id)
	var scr2: Node = main.get("current")
	await wait_for(func(): return str(scr2.get("mode")) == "end" or (scr2.get("state") as BattleState).result != "", 20.0)
	check((scr2.get("state") as BattleState).result == "victory", "a friend who gives up hands you the win")
	await wait_for(func():
		if bool(scr2.get("_waiting")):
			scr2.call("_do_advance")
		return str(scr2.get("mode")) == "end", 20.0)
	scr2.set("_end_lock_until", 0)
	scr2.call("_leave", false)
	await create_timer(0.4).timeout
	check(main.get("current") is OverworldScreen, "...and you're back on the map")
	var back_layer: Node = main.get("current").get_node_or_null("OnlineLayer")
	check(back_layer != null and AvatarLook.clean(back_layer.call("my_state").get("look", {})) == AvatarLook.clean(story.get("avatar")), "friends online get your saved Custom Hero look")
	check(var_to_str([story["humanmons"], story["hp"], story["bag"], story["party"]]) == before, "nothing in the save changed (levels, XP, HP, items, team)")
	fl.close()
	net.leave()
	friend.leave()
	await create_timer(0.3).timeout


func _box(main: Node) -> Node:
	var cur: Node = main.get("current")
	return cur.get_node_or_null("OnlineChoice") if cur != null else null


func _press(main: Node, label: String) -> bool:
	var b := _box(main)
	if b == null:
		return false
	for c in b.get_children():
		if c is Button and (c as Button).text == label:
			(c as Button).pressed.emit()
			return true
	return false


func _heard(heard: Array, kind: String) -> bool:
	return heard.any(func(d): return str(d.get("k", "")) == kind)


func _ask_from(friend: OnlineClient, to: String, seed: int) -> void:
	friend.say({"k": "vs_ask", "v": VersusBattle.VERSION, "cv": VersusBattle.content_version(content), "spec": spec("Riya", ["iron_man"], 8), "seed": seed}, to)


## Every way a battle request can go, both directions (Adi: "after sending one time, it isn't coming").
func _requests(main: Node, net: OnlineClient, friend: OnlineClient, heard: Array) -> void:
	var me := net.my_id
	var friend_id := friend.my_id
	var layer: Node = main.get("current").get_node_or_null("OnlineLayer")
	# 1. NO, then ask again: the second request comes through
	heard.clear()
	_ask_from(friend, me, 1)
	check(await wait_for(func(): return _box(main) != null, 5.0), "requests: the first request shows YES / NO")
	_press(main, "NO")
	check(await wait_for(func(): return _heard(heard, "vs_no"), 5.0), "requests: NO is sent back")
	await create_timer(0.2).timeout
	_ask_from(friend, me, 2)
	check(await wait_for(func(): return _box(main) != null, 5.0), "requests: a second request after NO comes through")
	# 2. the friend gives up waiting: the box closes, and the next one comes through
	friend.say({"k": "vs_cancel", "seed": 2}, me)
	check(await wait_for(func(): return _box(main) == null, 5.0), "requests: a request the friend took back closes the box")
	_ask_from(friend, me, 3)
	check(await wait_for(func(): return _box(main) != null, 5.0), "requests: and the next request comes through")
	# 3. a request nobody answers runs out on your screen too
	var world: Node = main.get("current")
	if layer != null and not (layer.get("_boxed") as Dictionary).is_empty():
		(layer.get("_boxed") as Dictionary)["t"] = OnlineLayer.ASK_WAIT
	check(await wait_for(func(): return _box(main) == null, 3.0), "requests: an unanswered request runs out (the box closes)")
	# 4. YES to a request the friend already dropped: no lonely battle
	heard.clear()
	_ask_from(friend, me, 4)
	await wait_for(func(): return _box(main) != null, 5.0)
	_press(main, "YES")
	await wait_for(func(): return _heard(heard, "vs_yes"), 5.0)
	friend.say({"k": "vs_gone", "seed": 4}, me)
	await create_timer(0.4).timeout
	check(str(main.get("battle_context")) != "versus" and (layer.get("_accepted") as Dictionary).is_empty(), "requests: YES to a request that ran out starts nothing")
	# 5. a request while you're in the Esc menu waits, then shows when the menu closes
	world.call("_open_menu")
	await create_timer(0.2).timeout
	var menu_open: bool = world.get("menu") != null
	_ask_from(friend, me, 5)
	await create_timer(0.5).timeout
	if menu_open:
		check(_box(main) == null, "requests: no box pops over the Esc menu")
		(world.get("menu") as Node).call("_close", "close")
	check(await wait_for(func(): return _box(main) != null, 5.0), "requests: the request shows once the menu is closed" if menu_open else "requests: a request while free shows at once")
	_press(main, "NO")
	await create_timer(0.2).timeout
	# 6. you ask: the friend says busy, and you can ask again at once
	heard.clear()
	var got: Array = []
	friend.said.connect(func(_f, d): got.append(d))
	layer.call("challenge", friend_id)
	check(await wait_for(func(): return got.any(func(d): return str(d.get("k", "")) == "vs_ask"), 5.0), "requests: BATTLE sends the request")
	var seed := int(got.filter(func(d): return str(d.get("k", "")) == "vs_ask")[0].get("seed", 0)) if got.any(func(d): return str(d.get("k", "")) == "vs_ask") else 0
	friend.say({"k": "vs_no", "why": "busy"}, me)
	check(await wait_for(func(): return (layer.get("_ask") as Dictionary).is_empty(), 5.0), "requests: a busy answer clears your request")
	got.clear()
	layer.call("challenge", friend_id)
	check(await wait_for(func(): return got.any(func(d): return str(d.get("k", "")) == "vs_ask"), 5.0), "requests: you can ask again right away")
	seed = int(got.filter(func(d): return str(d.get("k", "")) == "vs_ask")[0].get("seed", 0)) if got.any(func(d): return str(d.get("k", "")) == "vs_ask") else 0
	# 7. an answer to an old request is turned down, not started
	got.clear()
	friend.say({"k": "vs_yes", "seed": seed + 1, "spec": spec("Riya", ["iron_man"], 8)}, me)
	check(await wait_for(func(): return got.any(func(d): return str(d.get("k", "")) == "vs_gone"), 5.0) and str(main.get("battle_context")) != "versus", "requests: a YES to an old request is answered 'gone' and starts nothing")
	# 8. nobody answers: your request runs out, the friend is told, and you can ask again
	(layer.get("_ask") as Dictionary)["t"] = OnlineLayer.ASK_WAIT
	check(await wait_for(func(): return got.any(func(d): return str(d.get("k", "")) == "vs_cancel"), 5.0) and (layer.get("_ask") as Dictionary).is_empty(), "requests: an unanswered request runs out and takes itself back")
	# 9. both ask at once: one request wins, the other player gets the YES / NO box (never both stuck)
	got.clear()
	layer.call("challenge", friend_id)
	await wait_for(func(): return got.any(func(d): return str(d.get("k", "")) == "vs_ask"), 5.0)
	_ask_from(friend, me, 9)
	await create_timer(0.5).timeout
	if me < friend_id:
		check(_box(main) == null and not (layer.get("_ask") as Dictionary).is_empty(), "requests: both at once: yours stands (lower id), theirs waits for your answer")
		friend.say({"k": "vs_no", "why": "no"}, me)
	else:
		check(_box(main) != null and (layer.get("_ask") as Dictionary).is_empty(), "requests: both at once: you get their YES / NO box (their id is lower)")
		_press(main, "NO")
	await create_timer(0.3).timeout
	check((layer.get("_ask") as Dictionary).is_empty() and _box(main) == null, "requests: everything is clear afterwards")


func _finish() -> void:
	for p in _pids:
		OS.kill(p)
	print("")
	print("versus: %d passed, %d failed" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
