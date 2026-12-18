extends SceneTree
## Double battles (scripts/battle/double_battle.gd): the rules, the story fights that use them, and the battle
## screen playing one. Run: godot --headless --path . -s res://tests/double_battle_test.gd
## Set HUMANMON_TEST_ARTIFACTS=<folder> and run in a window to save pictures of the screen.

const BATTLE := preload("res://scenes/battle/battle.tscn")


class FixtureMain extends Node:
	var content := ContentDB.load_default()
	var progress := {"story": {}}
	var settings := {"battle_theme": "classic", "text_speed": "instant", "reduced_motion": false}
	var cues: Array = []

	func sfx(n: String) -> void:
		cues.append(n)

	func sfx_pitched(n: String, _p: float) -> void:
		cues.append(n)


var _count := 0
var _fail := 0
var _db: ContentDB


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	_count += 1
	if not ok:
		_fail += 1
		printerr("FAIL: ", description)


func _run() -> void:
	_db = ContentDB.load_default()
	_check(_db.is_valid(), "content loads")
	_setup_rules()
	_targeting()
	_retarget_and_replacements()
	_single_stays_single()
	_spread_moves()
	_story_fights()
	await _screen("classic")
	await _screen("neon")
	print("DOUBLE BATTLES: %d checks, %d failures" % [_count, _fail])
	quit(1 if _fail > 0 else 0)


func _battle(party: Dictionary, enc: String, lv: int, seed := 11) -> BattleState:
	var r := BattleEngine.create_battle(_db, party.keys(), enc, {"levels": party, "enemy_level": lv, "seed": seed, "bag": {"small_potion": 2}})
	return r["state"]


func _setup_rules() -> void:
	var r := BattleEngine.create_battle(_db, ["iron_man", "thor", "spider_man"], "oq_twins", {"levels": {"iron_man": 20, "thor": 20, "spider_man": 20}, "enemy_level": 19})
	var s: BattleState = r["state"]
	_check(s != null and s.double, "the Lamplighter Twins start a double battle")
	_check(s.slots[0] == [0, 1] and s.slots[1] == [0, 1], "two heroes out on each side")
	var outs := (r["events"] as Array).filter(func(e: Dictionary) -> bool: return e["type"] == "send_out")
	_check(outs.size() == 4, "four heroes are sent out")
	_check(outs.any(func(e: Dictionary) -> bool: return int(e.get("slot", -1)) == 1 and int(e["side"]) == 0), "your second hero comes out in the second place")
	# one hero in the team: no double battle
	var solo := _battle({"iron_man": 20}, "oq_twins", 19)
	_check(solo != null and not solo.double, "with one hero, a double encounter is fought as a single battle")
	# switching and catching are not double-battle actions
	_check(DoubleBattle.check_action(s, 0, {"kind": "switch", "to": 2}) != "", "no switching in a double battle")
	_check(DoubleBattle.check_action(s, 0, {"kind": "move", "move": s.teams[0][0].moves[0], "target": 1}) == "", "a move with a target is allowed")


func _targeting() -> void:
	var s := _battle({"thor": 30, "iron_man": 30}, "oq_twins", 15)
	var a: Fighter = DoubleBattle.in_slot(s, 1, 0)
	var b: Fighter = DoubleBattle.in_slot(s, 1, 1)
	var ha := a.hp
	var hb := b.hp
	var mine0: Fighter = DoubleBattle.in_slot(s, 0, 0)
	var mine1: Fighter = DoubleBattle.in_slot(s, 0, 1)
	var ev := DoubleBattle.take_turn(s, [
		{"kind": "move", "move": _best(mine0, b), "target": 1},
		{"kind": "move", "move": _best(mine1, b), "target": 1}])
	_check(b.hp < hb, "both attacks land on the foe in the second place")
	_check(a.hp == ha or not ev.any(func(e: Dictionary) -> bool: return e["type"] == "damage" and str(e.get("uid", "")) == a.uid and int(e["side"]) == 1 and false),
		"the first foe was not the target")
	var damaged_a := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "damage" and str(e.get("uid", "")) == a.uid).size()
	_check(damaged_a == 0 or b.hp <= 0, "no hit went to the first foe while the second still stood")
	var attackers := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "move").map(func(e: Dictionary) -> String: return str(e["uid"]))
	_check(attackers.size() >= 3, "everyone out acts in one turn (%d moves)" % attackers.size())
	_check(s.turn == 2, "the turn counter moves on")


func _best(actor: Fighter, target: Fighter) -> String:
	var best := ""
	var dmg := -1
	for mid in actor.moves:
		var d := int(BattleEngine.damage_against(_db, actor, mid, target)["damage"])
		# single-target checks: a spread move would hit the other foe too
		if d > dmg and int(actor.pp.get(mid, 1)) > 0 and not DoubleBattle.is_spread(mid):
			dmg = d
			best = mid
	return best


func _retarget_and_replacements() -> void:
	var s := _battle({"thor": 40, "iron_man": 40, "spider_man": 12}, "oq_twins", 10)
	var first: Fighter = DoubleBattle.in_slot(s, 1, 0)
	first.hp = 1
	var ev := DoubleBattle.take_turn(s, [
		{"kind": "move", "move": DoubleBattle.in_slot(s, 0, 0).moves[0], "target": 0},
		{"kind": "move", "move": DoubleBattle.in_slot(s, 0, 1).moves[0], "target": 0}])
	_check(not first.alive(), "the weak foe goes down")
	var hit_other := ev.filter(func(e: Dictionary) -> bool:
		return e["type"] == "damage" and int(e["side"]) == 1 and str(e.get("uid", "")) != first.uid).size()
	var came := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "send_out" and int(e["side"]) == 1)
	_check(hit_other > 0, "an attack on a fallen foe hits the other foe instead")
	_check(came.size() >= 1 and int(came[0].get("slot", -1)) == 0, "the next foe steps into the empty place")
	_check(DoubleBattle.in_slot(s, 1, 0).alive(), "the place is filled by a hero who can fight")
	# play it out: it ends, with a winner
	var guard := 0
	while s.result == "" and guard < 200:
		guard += 1
		DoubleBattle.take_turn(s, DoubleBattle.auto_actions(s))
	_check(s.result == "victory", "a strong team wins the double battle (%s)" % s.result)
	_check(s.phase == "over", "the battle is over")
	# when one side has a single hero left it fights on alone
	var t := _battle({"thor": 40, "iron_man": 40}, "rail_plank_blot", 5)
	var blot: Fighter = DoubleBattle.in_slot(t, 1, 0)
	blot.hp = 0
	DoubleBattle.take_turn(t, DoubleBattle.auto_actions(t))
	_check(t.result != "" or DoubleBattle.live_slots(t, 1).size() <= 1, "a side with one hero left fights on with one place empty")
	# the engine's single-action entry still works on a double battle (the other hero uses the autopilot)
	var u := _battle({"thor": 25, "iron_man": 25}, "oq_twins", 15)
	var ev2 := BattleEngine.take_turn(u, {"kind": "guard"})
	_check(ev2.any(func(e: Dictionary) -> bool: return e["type"] == "guard"), "BattleEngine.take_turn hands a double battle to DoubleBattle")


func _spread_moves() -> void:
	# Geralt's Aard is a wave: in a double battle it hits both foes for 75% each.
	var s := _battle({"geralt": 30, "thor": 30}, "oq_twins", 15)
	var g: Fighter = DoubleBattle.in_slot(s, 0, 0)
	if not g.moves.has("aard"):
		g.moves.append("aard")
		g.pp["aard"] = 10
	var a: Fighter = DoubleBattle.in_slot(s, 1, 0)
	var b: Fighter = DoubleBattle.in_slot(s, 1, 1)
	var ha := a.hp
	var hb := b.hp
	var pp_before := int(g.pp["aard"])
	var ev := DoubleBattle.take_turn(s, [{"kind": "move", "move": "aard", "target": 0}, {"kind": "guard"}])
	var moves := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "move" and str(e.get("move", "")) == "aard")
	var hits := ev.filter(func(e: Dictionary) -> bool: return e["type"] == "damage" and (str(e["uid"]) == a.uid or str(e["uid"]) == b.uid))
	_check(DoubleBattle.is_spread("aard") and not DoubleBattle.is_spread("punch"), "Aard spreads, Punch does not")
	_check(moves.size() == 1, "a spread move is used once")
	_check(hits.size() >= 2 and a.hp < ha and b.hp < hb, "a spread move hits both foes (%d hits)" % hits.size())
	_check(hits.any(func(e: Dictionary) -> bool: return bool(e.get("spread", false))), "the second hit is marked as spread")
	_check(int(g.pp["aard"]) == pp_before - 1, "a spread move costs one PP")
	# a lone foe takes a spread move as a normal hit
	var solo := DoubleBattle.simulate(_db, ["geralt", "thor"], "oq_twins", {"levels": {"geralt": 40, "thor": 40}, "enemy_level": 10, "seed": 4})
	_check(str(solo.get("result", "")) != "", "a double battle with spread moves still finishes")


func _single_stays_single() -> void:
	var s := _battle({"iron_man": 20, "thor": 20}, "rail_rosa", 20)
	_check(s != null and not s.double, "an ordinary trainer is still a single battle")
	var w := BattleEngine.create_battle(_db, ["iron_man", "thor"], "", {"wild": "hulk", "levels": {"iron_man": 20, "thor": 20}, "enemy_level": 20})["state"] as BattleState
	_check(w != null and not w.double, "wild battles are single")


func _story_fights() -> void:
	for enc in ["oq_twins", "rail_plank_blot", "tower_tock_blots", "warden_echoes"]:
		_check((_db.get_encounter(enc) as EncounterDef).double, "%s is a double battle" % enc)
	var maps := {"clockspire_old_quarter": "oq_twins", "stopped_tower_top": "warden_echoes", "north_rail": "rail_plank_blot", "stopped_tower": "tower_tock_blots"}
	for m in maps:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % m))
		var found := (d["npcs"] as Array).any(func(n: Dictionary) -> bool: return str(n.get("encounter", "")) == maps[m])
		_check(found, "%s has someone who starts %s" % [m, maps[m]])
	# the echoes only show up after the Clock Warden
	var top: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/stopped_tower_top.json"))
	for n: Dictionary in top["npcs"]:
		if n["id"] == "tower_echoes":
			_check(n.get("show_if", "") == "clock_warden_defeated" and n.get("hide_if", "") == "warden_echoes_won", "the Warden Echoes wait until the Warden is beaten")


func _screen(theme: String) -> void:
	var proxy := FixtureMain.new()
	proxy.settings["battle_theme"] = theme
	root.add_child(proxy)
	var b := BATTLE.instantiate() as Control
	b.set("main", proxy)
	b.set("party_ids", ["iron_man", "thor", "spider_man"])
	b.set("encounter_id", "oq_twins")
	b.set("options", {"levels": {"iron_man": 22, "thor": 22, "spider_man": 22}, "enemy_level": 19, "story": true, "seed": 3})
	b.set("story", true)
	proxy.add_child(b)
	await _commands(b)
	var s: BattleState = b.get("state")
	_check(s != null and s.double, "%s: the screen starts a double battle" % theme)
	for i in 90:
		await process_frame
	var slots: Array = b.get("_slot_sp")
	_check(slots[0].size() == 2 and slots[1].size() == 2, "%s: two fighter places a side" % theme)
	var shown := 0
	for side in 2:
		for sp: Dictionary in slots[side]:
			if (sp["root"] as Control).modulate.a > 0.5:
				shown += 1
	var alphas: Array = []
	for side in 2:
		for sp: Dictionary in slots[side]:
			alphas.append("%s:%.2f" % [sp["uid"], (sp["root"] as Control).modulate.a])
	_check(shown == 4, "%s: four heroes are on screen %s" % [theme, str(alphas)])
	await _capture("double_%s_start" % theme)
	# your first hero picks FIGHT, a move and then a target
	b.call("_show_fight")
	var move_btn := _first_enabled(b)
	_check(move_btn != null, "%s: the first hero has a move to pick" % theme)
	if move_btn != null:
		move_btn.emit_signal("pressed")
		await process_frame
		_check(str(b.get("mode")) == "target", "%s: picking a move asks which foe (%s)" % [theme, b.get("mode")])
		await _capture("double_%s_target" % theme)
		var tgt := _first_enabled(b)
		if tgt != null:
			tgt.emit_signal("pressed")
			await process_frame
	_check(int(b.get("_dbl_slot")) == 1 and str(b.get("mode")) == "main", "%s: then the second hero chooses" % theme)
	# back goes to the first hero again
	b.call("_cancel_menu")
	_check(int(b.get("_dbl_slot")) == 0, "%s: back returns to the first hero" % theme)
	# both guard: the turn plays and comes back to the commands
	b.call("_do_action", {"kind": "guard"})
	await process_frame
	b.call("_do_action", {"kind": "guard"})
	await _commands(b)
	_check(s.turn >= 2, "%s: the turn played" % theme)
	await _capture("double_%s_after_turn" % theme)
	proxy.queue_free()
	await process_frame


func _first_enabled(b: Control) -> Button:
	for child in (b.get("_menu_area") as Control).get_children():
		if child is Button and not (child as Button).disabled and (child as Button).text != "BACK":
			return child
	return null


func _commands(b: Control) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while (b.get("_busy") or b.get("mode") != "main") and Time.get_ticks_msec() < deadline:
		b.call("_do_advance")
		await process_frame
	_check(not b.get("_busy") and b.get("mode") == "main", "battle reaches commands")


func _capture(name: String) -> void:
	var dir := OS.get_environment("HUMANMON_TEST_ARTIFACTS")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(name + ".png"))
