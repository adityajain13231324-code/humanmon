extends SceneTree
## REWIND (the Clock Warden's power): earned with clock_warden_defeated, SPECIAL > REWIND, once per battle, winds the
## whole field back to the start of the last turn. Rules, 2v2, the replace screen, and the real battle screen playing it.
## godot --headless --path . -s tests/rewind_test.gd

const BATTLE := preload("res://scenes/battle/battle.tscn")

var checks := 0
var failures := 0
var db: ContentDB


class FixtureMain extends Node:
	var content := ContentDB.load_default()
	var progress := {"story": {}}
	var settings := {"battle_theme": "classic", "text_speed": "instant", "reduced_motion": false, "battle_speed": "2x"}
	var sounds: Array = []

	func sfx(n: String) -> void:
		sounds.append(n)

	func sfx_pitched(n: String, _p: float) -> void:
		sounds.append(n)

	func music(_n: String, _f := 0.0) -> void:
		pass


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func battle(party: Dictionary, enc: String, specials: Array, extra := {}) -> BattleState:
	var o := {"levels": party, "enemy_level": 30, "story": true, "seed": 11, "specials": specials,
		"bag": {"small_potion": 2}}
	o.merge(extra, true)
	var r := BattleEngine.create_battle(db, party.keys(), enc, o)
	check(r["state"] != null, "battle starts: %s" % str(r["errors"]))
	return r["state"]


func has_option(s: BattleState, id: String) -> bool:
	return BattleEngine.special_options(s).any(func(o: Dictionary): return str(o["id"]) == id)


func option(s: BattleState, id: String) -> Dictionary:
	for o: Dictionary in BattleEngine.special_options(s):
		if str(o["id"]) == id:
			return o
	return {}


func first_move(s: BattleState) -> Dictionary:
	var f := s.fighter(0)
	for mid in f.moves:
		if int(f.pp[mid]) > 0:
			return {"kind": "move", "move": mid}
	return {"kind": "move", "move": MoveDef.WILD_SWING}


func earn_test() -> void:
	var off := Progression.battle_options({"flags": {}}, ["goku"])
	check(not (off["specials"] as Array).has("rewind"), "no REWIND before the Clock Warden is beaten")
	var on := Progression.battle_options({"flags": {"clock_warden_defeated": true}}, ["goku"])
	check((on["specials"] as Array).has("rewind"), "beating the Clock Warden earns REWIND")
	var s := battle({"goku": 30}, "clock_warden", ["ultimate"])
	check(not has_option(s, "rewind"), "not earned: SPECIAL shows no REWIND")


func rules_test() -> void:
	var s := battle({"goku": 30, "naruto": 30}, "clock_warden", ["ultimate", "scan", "rewind"])
	check(has_option(s, "rewind"), "earned: SPECIAL lists REWIND")
	check(not bool(option(s, "rewind")["enabled"]), "REWIND is greyed out before the first turn")
	check(BattleEngine.check_action(s, {"kind": "rewind"}) != "", "nothing to rewind on turn 1")
	var before := s.snapshot()
	var me_hp := s.fighter(0).hp
	var foe_hp := s.fighter(1).hp
	var meter := s.fighter(0).ultimate_meter
	var act := first_move(s)
	var pp_before := int(s.fighter(0).pp[act["move"]])
	var ev1 := BattleEngine.take_turn(s, act)
	check(s.turn == 2, "a normal turn passes")
	check(s.fighter(1).hp < foe_hp or s.fighter(0).hp < me_hp, "the turn changed someone's HP")
	check(bool(option(s, "rewind")["enabled"]), "REWIND lights up after a turn")
	var ev := BattleEngine.take_turn(s, {"kind": "rewind"})
	check(ev.size() >= 1 and str(ev[0]["type"]) == "rewind_time", "REWIND plays its event")
	check(s.snapshot() == before, "everything is back as it was at the start of the turn (HP, PP, turn, bag)")
	check(s.fighter(0).hp == me_hp and s.fighter(1).hp == foe_hp, "both HP bars are wound back")
	check(int(s.fighter(0).pp[act["move"]]) == pp_before, "the PP spent last turn comes back")
	check(s.fighter(0).ultimate_meter == meter, "the ULTIMATE meter is wound back too")
	check(s.rewind_used, "REWIND is spent")
	check(s.turn == 1 and s.phase == "choose", "it's your choice again, on the same turn")
	# the same choice gives the same result: luck winds back too
	var ev2 := BattleEngine.take_turn(s, act)
	var dmg1: Array = ev1.filter(func(e: Dictionary): return str(e["type"]) == "damage").map(func(e: Dictionary): return int(e.get("hp_after", -1)))
	var dmg2: Array = ev2.filter(func(e: Dictionary): return str(e["type"]) == "damage").map(func(e: Dictionary): return int(e.get("hp_after", -1)))
	check(dmg1 == dmg2, "the same move after a REWIND lands the same way (luck rewinds too)")
	# once per battle
	check(BattleEngine.check_action(s, {"kind": "rewind"}) == "REWIND is used up for this battle.", "only once per battle")
	check(not bool(option(s, "rewind")["enabled"]), "REWIND stays greyed out for the rest of the battle")
	check(str(BattleEngine.take_turn(s, {"kind": "rewind"})[0]["type"]) == "error", "a second REWIND is refused")
	# items used in the rewound turn come back
	var s2 := battle({"goku": 30}, "clock_warden", ["rewind"])
	s2.fighter(0).hp -= 40
	BattleEngine.take_turn(s2, {"kind": "item", "item": "small_potion", "target": 0})
	check(int(s2.bag.get("small_potion", 0)) == 1, "a potion was used")
	BattleEngine.take_turn(s2, {"kind": "rewind"})
	check(int(s2.bag.get("small_potion", 0)) == 2, "REWIND gives the potion back")
	# special moves (1 PP each) come back
	var s3 := battle({"goku": 40}, "clock_warden", ["rewind"])
	var arts: Array = db.specials_of("goku")
	if not arts.is_empty() and s3.fighter(0).arts.has(str(arts[0])):
		BattleEngine.take_turn(s3, {"kind": "art", "move": str(arts[0])})
		var used := int(s3.fighter(0).pp.get(str(arts[0]), 0)) == 0
		BattleEngine.take_turn(s3, {"kind": "rewind"})
		check(used and int(s3.fighter(0).pp.get(str(arts[0]), 0)) == 1, "a SPECIAL MOVE used last turn is ready again")


## A new field on BattleState or Fighter must be copied too, or REWIND (and clone) would quietly forget it.
func copy_test() -> void:
	var s := battle({"goku": 30, "naruto": 30}, "clock_warden", ["ultimate", "scan", "rewind"])
	for i in 3:
		BattleEngine.take_turn(s, first_move(s))
	s.tutorial = "copy_check"
	s.tutorial_transformed = true
	var c := s.clone()
	var missed: Array = []
	for p: Dictionary in s.get_property_list():
		var n := str(p["name"])
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and n not in ["teams", "rewind_point", "content"]:
			if str(c.get(n)) != str(s.get(n)):
				missed.append(n)
	var f: Fighter = s.teams[0][0]
	var fc := f.clone()
	for p: Dictionary in f.get_property_list():
		var n := str(p["name"])
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and str(fc.get(n)) != str(f.get(n)):
			missed.append("Fighter." + n)
	check(missed.is_empty(), "clone and REWIND copy every battle field (missed: %s)" % str(missed))


func places_test() -> void:
	# training: no REWIND
	var r := BattleEngine.create_battle(db, ["goku"], "", {"training": true, "specials": ["rewind"]})
	var tr: BattleState = r["state"]
	if tr != null:
		check(not has_option(tr, "rewind"), "no REWIND in training")
	# Valgrim's lesson: the story loss can't be undone
	var levels := {}
	for p in ["goku", "naruto"]:
		levels[p] = 30
	var r2 := BattleEngine.create_battle(db, ["goku", "naruto"], BattleEngine.STORM_LESSON,
		{"levels": levels, "enemy_level": BattleEngine.STORM_LESSON_LEVEL, "story": true, "seed": 3, "specials": ["rewind"]})
	var st: BattleState = r2["state"]
	if st != null:
		BattleEngine.take_turn(st, BattleEngine.auto_action(st))
		check(not has_option(st, "rewind") and BattleEngine.check_action(st, {"kind": "rewind"}) != "", "no REWIND in Valgrim's storm lesson")
	# wild battles allow it
	var w := battle({"goku": 30}, "clock_warden", ["rewind"])
	check(has_option(w, "rewind"), "boss battles allow REWIND")


func replace_test() -> void:
	# your hero goes down: REWIND from the "who's next" screen brings them back
	var s := battle({"goku": 12, "naruto": 12}, "clock_warden", ["rewind"], {"enemy_level": 45})
	var guard := 0
	var snap := {}
	while s.phase == "choose" and s.result == "" and guard < 30:
		guard += 1
		snap = s.snapshot()
		BattleEngine.take_turn(s, first_move(s))
	check(s.phase == "replace", "the lead hero was knocked out (turn %d)" % s.turn)
	if s.phase != "replace":
		return
	check(BattleEngine.rewind_problem(s) == "", "REWIND works on the replace screen")
	BattleEngine.take_turn(s, {"kind": "rewind"})
	check(s.phase == "choose" and s.fighter(0).alive(), "the knocked-out hero stands again")
	check(s.snapshot() == snap, "the field is as it was before the knock-out turn")


func double_test() -> void:
	var s := battle({"iron_man": 20, "thor": 20, "spider_man": 20}, "oq_twins", ["rewind"], {"enemy_level": 19})
	check(s.double, "the Lamplighter Twins are a double battle")
	var before := s.snapshot()
	var acts: Array = DoubleBattle.auto_actions(s)
	DoubleBattle.take_turn(s, acts)
	check(s.snapshot() != before, "a double turn changes the field")
	check(DoubleBattle.check_action(s, 0, {"kind": "rewind"}) == "", "REWIND is allowed in a double battle")
	BattleEngine.take_turn(s, {"kind": "rewind"})
	var now := s.snapshot()
	# in a double battle `active` only says who is being looked at, so compare the field without it
	now.erase("active")
	before.erase("active")
	if now != before:
		printerr(now, "\n", before)
	check(now == before, "REWIND winds back both sides in a double battle")
	check(s.rewind_used, "and it is spent")


func screen_test(reduced: bool) -> void:
	var proxy := FixtureMain.new()
	proxy.settings["reduced_motion"] = reduced
	root.add_child(proxy)
	var b := BATTLE.instantiate() as Control
	b.set("main", proxy)
	b.set("party_ids", ["goku"])
	b.set("encounter_id", "clock_warden")
	b.set("options", {"levels": {"goku": 30}, "enemy_level": 30, "story": true, "seed": 3, "specials": ["ultimate", "scan", "rewind"]})
	b.set("story", true)
	proxy.add_child(b)
	await settle(b, 6000)
	var st: BattleState = b.get("state")
	var foe_hp := st.fighter(1).hp
	var me_hp := st.fighter(0).hp
	b.call("_do_action", first_move(st))
	await settle(b, 20000)
	check(st.fighter(1).hp != foe_hp or st.fighter(0).hp != me_hp, "a turn played on the screen")
	b.call("_show_special")
	var shown := false
	for c in (b.get("_menu_area") as Control).get_children():
		if c is Button and str(c.get_meta("special_id", "")) == "rewind" and not (c as Button).disabled:
			shown = true
	check(shown, "SPECIAL shows REWIND, ready")
	var fx_seen := false
	b.call("_do_rewind")
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		for c in b.get_children():
			if c is RewindFX:
				fx_seen = true
		var m := str(b.get("mode"))
		if not bool(b.get("_busy")) and m == "main":
			break
		if not bool(b.get("_typing")) and bool(b.get("_waiting")):
			b.call("_do_advance")
		await process_frame
	await create_timer(1.0).timeout
	var left := 0
	for c in b.get_children():
		if c is RewindFX:
			left += 1
	var tag := " (reduced motion)" if reduced else ""
	check(fx_seen and left == 0, "the rewind effect plays and cleans up" + tag)
	check(proxy.sounds.has("time_rewind"), "the rewind sound plays" + tag)
	check(st.fighter(1).hp == foe_hp and st.fighter(0).hp == me_hp, "the field is wound back" + tag)
	var disp: Dictionary = b.get("_disp_hp")
	check(int(disp.get(st.fighter(0).uid, -1)) == me_hp and int(disp.get(st.fighter(1).uid, -1)) == foe_hp, "the HP cards show the wound-back HP" + tag)
	check(str(b.get("mode")) == "main", "you're back at the command menu" + tag)
	check((b.get("_sprite")[0]["root"] as Control).modulate.a > 0.99 and (b.get("_sprite")[1]["root"] as Control).modulate.a > 0.99, "both fighters are visible" + tag)
	proxy.queue_free()
	await process_frame


func settle(b: Control, ms: int) -> void:
	var deadline := Time.get_ticks_msec() + ms
	await process_frame
	while Time.get_ticks_msec() < deadline:
		var m := str(b.get("mode"))
		if not bool(b.get("_busy")) and (m == "main" or m == "end" or m == "replace"):
			return
		if not bool(b.get("_typing")) and int(b.get("_attack_side")) < 0 and bool(b.get("_waiting")):
			b.call("_do_advance")
		await process_frame


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	Engine.time_scale = 6.0
	db = ContentDB.load_default()
	earn_test()
	rules_test()
	copy_test()
	places_test()
	replace_test()
	double_test()
	await screen_test(false)
	await screen_test(true)
	print("rewind_test: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
